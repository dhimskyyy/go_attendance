-- 0023_checkin_cutoff_late_marking.sql
-- Hard check-in window: [checkin_start, ontime_threshold] (default 06:00–07:15).
-- Past the threshold check-in is CLOSED (TOO_LATE); the attendance-scheduler
-- Edge Function auto-marks non-checked-in teachers as late for the day.
-- Teachers who skipped check-in may still check out; history then shows a
-- late row with no check-in photo.
--
-- Changes:
--   1. rpc_submit_check_in  : reject past ontime_threshold; adopt a scheduler
--                             placeholder late row (no check-in yet) so an
--                             on-time check-in still succeeds.
--   2. rpc_submit_check_out : allow check-out for late rows that have no
--                             check_in_at; guard double check-out.
--   3. derive_attendance_status: also fire on UPDATE OF check_in_at so the
--                             adoption path derives status/processing server-side.

-- ============================================================
-- 1. rpc_submit_check_in — hard window + placeholder adoption
-- ============================================================

create or replace function public.rpc_submit_check_in(
  p_lat double precision,
  p_lng double precision,
  p_distance int,
  p_photo_url text
) returns public.attendance
language plpgsql security definer as $$
declare
  me public.profiles%rowtype;
  s public.schools%rowtype;
  today date;
  now_local time;
  existing public.attendance%rowtype;
  row public.attendance;
begin
  select * into me from public.profiles where id = auth.uid();
  if not found then
    raise exception 'NO_PROFILE';
  end if;

  select * into s from public.schools where id = me.school_id;
  if not found then
    raise exception 'NO_SCHOOL';
  end if;

  today := (now() at time zone s.timezone)::date;
  now_local := (now() at time zone s.timezone)::time;

  -- Holiday gate (BR-22)
  if exists (
    select 1 from public.holidays
    where school_id = s.id and holiday_date = today
  ) then
    raise exception 'HOLIDAY';
  end if;

  -- Earliest check-in gate (BR-1)
  if now_local < s.checkin_start then
    raise exception 'TOO_EARLY';
  end if;

  -- Latest check-in gate (BR-2): after the on-time threshold the check-in
  -- window is closed; the scheduler marks the day as late instead.
  if now_local > s.ontime_threshold then
    raise exception 'TOO_LATE';
  end if;

  -- One row per day (BR-18/19). Adopt a scheduler placeholder late row
  -- (no check-in yet) so an on-time check-in still succeeds.
  select * into existing from public.attendance
   where teacher_id = me.id and attendance_date = today;

  if found then
    if existing.check_in_at is not null then
      raise exception 'DUPLICATE';
    end if;
    update public.attendance
       set check_in_at = now(),
           check_in_lat = p_lat,
           check_in_lng = p_lng,
           distance_m = p_distance,
           check_in_photo_url = p_photo_url
     where id = existing.id
     returning * into row;
    return row;
  end if;

  insert into public.attendance (
    teacher_id, school_id, attendance_date, check_in_at,
    check_in_lat, check_in_lng, distance_m, check_in_photo_url, status
  ) values (
    me.id, s.id, today, now(),
    p_lat, p_lng, p_distance, p_photo_url, 'present'
  )
  returning * into row;

  return row;
exception
  when unique_violation then
    raise exception 'DUPLICATE';
end; $$;

comment on function public.rpc_submit_check_in(double precision, double precision, int, text) is
  'Atomic check-in within [checkin_start, ontime_threshold]; rejects TOO_LATE after the threshold and adopts scheduler late placeholders.';

-- ============================================================
-- 2. rpc_submit_check_out — allow late no-check-in rows
-- ============================================================

create or replace function public.rpc_submit_check_out(
  p_attendance_id uuid,
  p_lat double precision,
  p_lng double precision,
  p_photo_url text
) returns public.attendance
language plpgsql security definer as $$
declare
  me public.profiles%rowtype;
  s public.schools%rowtype;
  att public.attendance%rowtype;
begin
  select * into me from public.profiles where id = auth.uid();
  if not found then
    raise exception 'NO_PROFILE';
  end if;

  select * into att from public.attendance where id = p_attendance_id;
  if not found then
    raise exception 'NOT_FOUND';
  end if;
  if att.teacher_id <> me.id then
    raise exception 'FORBIDDEN';
  end if;

  select * into s from public.schools where id = att.school_id;

  -- Check-out gate (BR-4)
  if (now() at time zone s.timezone)::time < s.checkout_start then
    raise exception 'CHECKOUT_TOO_EARLY';
  end if;

  -- Precondition (BR-20 updated): the daily row must exist and be open.
  -- Teachers who skipped check-in are auto-marked 'late' by the scheduler and
  -- may still check out; they simply have no check-in time / photo.
  if att.check_out_at is not null then
    raise exception 'ALREADY_CHECKED_OUT';
  end if;

  update public.attendance
    set check_out_at = now(),
        check_out_lat = p_lat,
        check_out_lng = p_lng,
        check_out_photo_url = p_photo_url,
        status = 'checked_out'
  where id = p_attendance_id
  returning * into att;

  return att;
end; $$;

comment on function public.rpc_submit_check_out(uuid, double precision, double precision, text) is
  'Atomic check-out with server-side 16:00 gate; allows late rows without a check-in and rejects already-closed rows.';

-- ============================================================
-- 3. derive_attendance_status — also derive on check-in adoption
-- ============================================================

create or replace function public.derive_attendance_status()
returns trigger language plpgsql as $$
declare
  s public.schools%rowtype;
  local_ci time;
begin
  select * into s from public.schools where id = new.school_id;

  -- processing_status from distance
  if new.distance_m is not null and new.distance_m > s.allowed_radius_m then
    new.processing_status := 'failed_location';
  else
    new.processing_status := 'valid';
  end if;

  -- late/on-time from server time in school tz (at check-in)
  if new.check_in_at is not null
     and new.status in ('present','late') then
    local_ci := (new.check_in_at at time zone s.timezone)::time;
    if local_ci > s.ontime_threshold then
      new.status := 'late';
      new.is_late := true;
    else
      new.status := 'present';
      new.is_late := false;
    end if;
  end if;

  return new;
end; $$;

drop trigger if exists trg_attendance_derive on public.attendance;
create trigger trg_attendance_derive
  before insert or update of check_in_at on public.attendance
  for each row execute function public.derive_attendance_status();

comment on function public.derive_attendance_status() is
  'Server-authoritative status/processing derivation (BR-2, BR-3, BR-16); also runs when a scheduler late placeholder is adopted into a real check-in.';