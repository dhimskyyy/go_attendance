-- 0003_attendance.sql
-- Attendance table: one row per teacher per day.
-- Per PRD §12.4 and TDD §7.4.

create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  school_id uuid not null references public.schools(id),
  attendance_date date not null,
  check_in_at timestamptz,
  check_out_at timestamptz,
  status text not null default 'present'
    check (status in ('present','late','checked_out','auto_checkout')),
  is_late boolean default false,
  processing_status text not null default 'valid'
    check (processing_status in ('valid','failed_location')),
  check_in_lat double precision,
  check_in_lng double precision,
  check_out_lat double precision,
  check_out_lng double precision,
  distance_m integer,
  check_in_photo_url text,
  check_out_photo_url text,
  working_duration_min integer,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  constraint uq_attendance_teacher_date unique (teacher_id, attendance_date)
);

create index if not exists idx_attendance_date on public.attendance(attendance_date);
create index if not exists idx_attendance_school_date on public.attendance(school_id, attendance_date);
create index if not exists idx_attendance_status on public.attendance(status);
create index if not exists idx_attendance_teacher on public.attendance(teacher_id);

comment on table public.attendance is
  'One mutable row per teacher per day; server derives status/processing.';
comment on constraint uq_attendance_teacher_date on public.attendance is
  'BR-18 / BR-19: one check-in per teacher per day.';
