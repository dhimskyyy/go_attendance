-- seed/seed.sql
-- Idempotent seed: one default school + admin user placeholder.
-- Production seeds must be applied via Supabase SQL editor after migrations.

insert into public.schools (
  id, name, address, latitude, longitude,
  allowed_radius_m, timezone, checkin_start, ontime_threshold, checkout_start
) values (
  '00000000-0000-0000-0000-000000000001',
  'Default School',
  'Jl. Default No. 1',
  -6.200000,
  106.816666,
  1000,
  'Asia/Jakarta',
  '06:00',
  '07:15',
  '16:00'
)
on conflict (id) do nothing;
