-- 0016_fix_profiles_recursive_policy.sql
-- Fixes infinite recursion in profiles RLS policy by using a security definer function.

-- 1. Create a security definer function that runs with database owner privileges
create or replace function public.is_admin_of_school(user_id uuid, target_school_id uuid)
returns boolean language plpgsql security definer as $$
begin
  return exists (
    select 1 from public.profiles
    where id = user_id and role = 'admin' and school_id = target_school_id
  );
end; $$;

-- 2. Drop the recursive policy and create a new one using the security definer function
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select using (
    id = auth.uid()
    or public.is_admin_of_school(auth.uid(), school_id)
  );

comment on function public.is_admin_of_school(uuid, uuid) is
  'Checks if a user is an admin for a specific school, bypassing RLS to avoid recursion.';
