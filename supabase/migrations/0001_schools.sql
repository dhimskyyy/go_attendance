-- 0001_schools.sql
-- Schools table: identity, geofence, timezone, and time-window defaults.
-- Per PRD §12.2 and TDD §7.4.

create extension if not exists "pgcrypto";

create table if not exists public.schools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  address text,
  latitude double precision not null,
  longitude double precision not null,
  allowed_radius_m integer not null default 1000,
  timezone text not null default 'Asia/Jakarta',
  checkin_start time not null default '06:00',
  ontime_threshold time not null default '07:15',
  checkout_start time not null default '16:00',
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create index if not exists idx_schools_name on public.schools(name);

comment on table public.schools is
  'School identity, geofence, timezone, and per-school time windows.';
