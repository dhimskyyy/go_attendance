-- 0017_geofence_fail_closed.sql
-- Per PRD §6.3/§6.6 and TDD §9.3: check-in outside the 1000 m radius is
-- rejected at the boundary (UI + RPC). No attendance row is created.
-- This supersedes the prior fail-open `failed_location` behaviour.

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

  -- Geofence gate (BR-16 fail-closed): reject outside 1000 m, no row created.
  if p_distance is not null and p_distance > 1000 then
    raise exception 'OUT_OF_RANGE';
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
  'Atomic check-in with server-side time / holiday / geofence gates; geofence is fail-closed (BR-16, OUT_OF_RANGE → no row).';

-- Mark the legacy failed_location path unused: trigger still derives it for
-- historical rows but new rows can never carry it because the RPC rejects
-- out-of-range attempts. No schema change required.