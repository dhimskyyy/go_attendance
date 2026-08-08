-- 0002_profiles.sql
-- Profiles table: 1:1 with auth.users. Holds role, school_id, identity data.
-- Per PRD §12.3 and TDD §7.4.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  school_id uuid not null references public.schools(id),
  role text not null default 'teacher' check (role in ('teacher','admin')),
  full_name text not null,
  nip text unique,
  phone text,
  email text not null,
  position text,
  avatar_url text,
  is_active boolean default true,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create index if not exists idx_profiles_school on public.profiles(school_id);
create index if not exists idx_profiles_role on public.profiles(role);

comment on table public.profiles is
  'Application user profile. Mirrors auth.users.id; role is the authz source.';
