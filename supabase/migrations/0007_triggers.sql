-- 0007_triggers.sql
-- Triggers: updated_at maintenance, derive_attendance_status, compute_working_duration.
-- Per PRD §12.8 and TDD §7.6.

-- updated_at maintenance
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end; $$;

drop trigger if exists trg_schools_updated on public.schools;
create trigger trg_schools_updated
  before update on public.schools
  for each row execute function public.set_updated_at();

drop trigger if exists trg_profiles_updated on public.profiles;
create trigger trg_profiles_updated
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_attendance_updated on public.attendance;
create trigger trg_attendance_updated
  before update on public.attendance
  for each row execute function public.set_updated_at();

-- Authoritative status derivation on check-in insert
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

  -- late/on-time from server time in school tz (only at check-in)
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
  before insert on public.attendance
  for each row execute function public.derive_attendance_status();

-- working duration on check-out
create or replace function public.compute_working_duration()
returns trigger language plpgsql as $$
begin
  if new.check_out_at is not null and new.check_in_at is not null then
    new.working_duration_min :=
      floor(extract(epoch from (new.check_out_at - new.check_in_at)) / 60)::int;
  end if;
  return new;
end; $$;

drop trigger if exists trg_attendance_duration on public.attendance;
create trigger trg_attendance_duration
  before update on public.attendance
  for each row execute function public.compute_working_duration();

comment on function public.set_updated_at() is
  'Touches updated_at to now() on every UPDATE.';
comment on function public.derive_attendance_status() is
  'Server-authoritative status/processing derivation (BR-2, BR-3, BR-16).';
comment on function public.compute_working_duration() is
  'Computes working_duration_min on check-out (BR-21).';
