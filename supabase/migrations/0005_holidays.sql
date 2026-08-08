-- 0005_holidays.sql
-- Holidays table per school; gates check-in on BR-22.
-- Per PRD §12.6 and TDD §7.4.

create table if not exists public.holidays (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id),
  holiday_date date not null,
  description text,
  created_at timestamptz default now(),
  constraint uq_holidays_school_date unique (school_id, holiday_date)
);

create index if not exists idx_holidays_school_date
  on public.holidays(school_id, holiday_date);

comment on table public.holidays is
  'Non-working days per school (BR-22).';
