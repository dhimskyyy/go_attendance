-- 0022_fix_handle_new_user_nip_phone.sql
-- Fix: handle_new_user() now persists nip and phone from raw_user_meta_data.
-- Previously (0008/0020) only full_name, email, school_id, role were saved,
-- so users who registered with nip/phone lost that data.
-- Also backfills existing profiles with nip/phone from auth.users metadata.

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

  insert into public.profiles (id, email, full_name, school_id, role, nip, phone)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    v_school_id,
    'teacher',
    nullif(new.raw_user_meta_data->>'nip', ''),
    nullif(new.raw_user_meta_data->>'phone', '')
  )
  on conflict (id) do nothing;

  return new;
end; $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

comment on function public.handle_new_user() is
  'Creates a profiles row when a new auth.users row appears. Saves full_name, nip, phone from metadata. Falls back to default school when school_id is missing.';

-- Backfill existing profiles: populate nip and phone from auth.users raw_user_meta_data
update public.profiles p
set
  nip = nullif(u.raw_user_meta_data->>'nip', ''),
  phone = nullif(u.raw_user_meta_data->>'phone', '')
from auth.users u
where p.id = u.id
  and (
    (p.nip is null and u.raw_user_meta_data->>'nip' is not null and u.raw_user_meta_data->>'nip' != '')
    or
    (p.phone is null and u.raw_user_meta_data->>'phone' is not null and u.raw_user_meta_data->>'phone' != '')
  );
