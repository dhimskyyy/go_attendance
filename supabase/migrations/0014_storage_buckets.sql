-- 0014_storage_buckets.sql
-- Storage buckets and policies for attendance photos + avatars.
-- Per PRD §13.4 and TDD §8.6 / §8.11.

insert into storage.buckets (id, name, public)
values ('attendance-photos', 'attendance-photos', false)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', false)
on conflict (id) do nothing;

-- attendance-photos: teacher writes under their own prefix; admin (same school) reads.
drop policy if exists "att_photos_insert_own" on storage.objects;
create policy "att_photos_insert_own"
  on storage.objects for insert
  with check (
    bucket_id = 'attendance-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "att_photos_update_own" on storage.objects;
create policy "att_photos_update_own"
  on storage.objects for update
  using (
    bucket_id = 'attendance-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "att_photos_select_own_or_admin" on storage.objects;
create policy "att_photos_select_own_or_admin"
  on storage.objects for select
  using (
    bucket_id = 'attendance-photos'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (
        select 1 from public.profiles me
        where me.id = auth.uid() and me.role = 'admin'
      )
    )
  );

-- avatars: owner writes; signed URLs for reads (owner + admin via edge function).
drop policy if exists "avatars_insert_own" on storage.objects;
create policy "avatars_insert_own"
  on storage.objects for insert
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "avatars_update_own" on storage.objects;
create policy "avatars_update_own"
  on storage.objects for update
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "avatars_select_own_or_admin" on storage.objects;
create policy "avatars_select_own_or_admin"
  on storage.objects for select
  using (
    bucket_id = 'avatars'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (
        select 1 from public.profiles me
        where me.id = auth.uid() and me.role = 'admin'
      )
    )
  );
