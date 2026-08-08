-- 0010_rls_policies.sql
-- RLS policies for all user tables.
-- Idempotent: every CREATE is preceded by DROP POLICY IF EXISTS.
-- Per PRD §13.3 and TDD §8.4.

-- ===== profiles =====
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select using (
    id = auth.uid()
    or exists (
      select 1 from public.profiles me
      where me.id = auth.uid()
        and me.role = 'admin'
        and me.school_id = profiles.school_id
    )
  );

drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles
  for insert with check (id = auth.uid());

drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles
  for update using (id = auth.uid());

drop policy if exists profiles_delete on public.profiles;
create policy profiles_delete on public.profiles
  for delete using (id = auth.uid());

-- ===== attendance =====
drop policy if exists attendance_select on public.attendance;
create policy attendance_select on public.attendance
  for select using (
    teacher_id = auth.uid()
    or exists (
      select 1 from public.profiles me
      where me.id = auth.uid()
        and me.role = 'admin'
        and me.school_id = attendance.school_id
    )
  );

drop policy if exists attendance_insert on public.attendance;
create policy attendance_insert on public.attendance
  for insert with check (teacher_id = auth.uid());

drop policy if exists attendance_update on public.attendance;
create policy attendance_update on public.attendance
  for update using (teacher_id = auth.uid());

drop policy if exists attendance_delete on public.attendance;
create policy attendance_delete on public.attendance
  for delete using (teacher_id = auth.uid());

-- ===== notifications =====
drop policy if exists notifications_select on public.notifications;
create policy notifications_select on public.notifications
  for select using (user_id = auth.uid());

drop policy if exists notifications_insert on public.notifications;
create policy notifications_insert on public.notifications
  for insert with check (user_id = auth.uid());

drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications
  for update using (user_id = auth.uid());

drop policy if exists notifications_delete on public.notifications;
create policy notifications_delete on public.notifications
  for delete using (user_id = auth.uid());

-- ===== holidays =====
drop policy if exists holidays_select on public.holidays;
create policy holidays_select on public.holidays
  for select using (
    exists (
      select 1 from public.profiles me
      where me.id = auth.uid() and me.school_id = holidays.school_id
    )
  );

-- ===== leave_requests =====
drop policy if exists leave_requests_select on public.leave_requests;
create policy leave_requests_select on public.leave_requests
  for select using (
    teacher_id = auth.uid()
    or exists (
      select 1 from public.profiles me
      where me.id = auth.uid()
        and me.role = 'admin'
        and me.school_id = (select school_id from public.profiles where id = leave_requests.teacher_id)
    )
  );

drop policy if exists leave_requests_insert on public.leave_requests;
create policy leave_requests_insert on public.leave_requests
  for insert with check (teacher_id = auth.uid());

drop policy if exists leave_requests_update on public.leave_requests;
create policy leave_requests_update on public.leave_requests
  for update using (teacher_id = auth.uid());
