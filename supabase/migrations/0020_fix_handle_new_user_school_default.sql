-- 0020_fix_handle_new_user_school_default.sql
-- Fix: Dashboard "Add user" and any signup without school_id meta
-- previously failed with "Database error creating new user" because
-- public.profiles.school_id is NOT NULL and the handle_new_user
-- trigger casted a NULL raw_user_meta_data->>'school_id' to uuid.
--
-- Per PRD §12.3 / TDD §7.4 / BR-23: roles still default to 'teacher';
-- admins are never created by self-signup. This migration only repairs
-- the trigger so user creation does not abort when school metadata is
-- missing (e.g. admin provisioning via Dashboard / SQL).
--
-- Forward-only migration; replaces the function in place.

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_school_id uuid;
  v_default_school_id uuid;
begin
  v_school_id := (new.raw_user_meta_data->>'school_id')::uuid;

  if v_school_id is null then
    select id
      into v_default_school_id
      from public.schools
      where id = '00000000-0000-0000-0000-000000000001';

    if v_default_school_id is null then
      select id
        into v_default_school_id
        from public.schools
      order by created_at asc
      limit 1;
    end if;

    if v_default_school_id is null then
      raise exception 'No school available to attach new user %.', new.id
        using hint = 'Run supabase/seed/seed.sql or insert a school before creating users.';
    end if;

    v_school_id := v_default_school_id;
  end if;

  insert into public.profiles (id, email, full_name, school_id, role)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    v_school_id,
    'teacher'
  )
  on conflict (id) do nothing;

  return new;
end; $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

comment on function public.handle_new_user() is
  'Creates a profiles row when a new auth.users row appears. Falls back to the seeded default school (id 00000000-0000-0000-0000-000000000001) when raw_user_meta_data lacks school_id, so Dashboard Add User no longer aborts with "Database error creating new user". Always sets role=''teacher''; admins are promoted via privileged SQL only (BR-23).';