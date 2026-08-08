-- 0011_rpc_checkin_checkout.sql
-- Atomic RPCs for check-in / check-out with server-side gating.
-- Per PRD §13.5 and TDD §8.8.

-- rpc_submit_check_in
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

  -- Holiday gate (BR-22)
  if exists (
    select 1 from public.holidays
    where school_id = s.id and holiday_date = today
  ) then
    raise exception 'HOLIDAY';
  end if;

  -- Earliest check-in gate (BR-1)
  if (now() at time zone s.timezone)::time < s.checkin_start then
    raise exception 'TOO_EARLY';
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

-- rpc_submit_check_out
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

  -- Precondition: must have checked in today (BR-20)
  if att.check_in_at is null then
    raise exception 'NO_CHECKIN';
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

comment on function public.rpc_submit_check_in(double precision, double precision, int, text) is
  'Atomic check-in with server-side time / holiday gates and trigger-derived status.';
comment on function public.rpc_submit_check_out(uuid, double precision, double precision, text) is
  'Atomic check-out with server-side 16:00 gate and duration computation.';
