-- 0021_fix_attendance_admin_select.sql
-- Admin opening /attendance/:id queries public.attendance directly.
-- The 0010 policy used an EXISTS subquery on public.profiles; that can
-- return zero rows (or time out) under RLS, so getAttendanceDetail maps
-- the empty result to ServerFailure. Align with 0016: use
-- public.is_admin_of_school() (SECURITY DEFINER) for the admin branch.
--
-- Also grant EXECUTE on the helper to authenticated (required on hosted
-- projects that revoke PUBLIC function execute) and mark
-- v_attendance_admin as security_invoker so it inherits base-table RLS.

grant execute on function public.is_admin_of_school(uuid, uuid) to authenticated;

drop policy if exists attendance_select on public.attendance;
create policy attendance_select on public.attendance
  for select using (
    teacher_id = auth.uid()
    or public.is_admin_of_school(auth.uid(), school_id)
  );

comment on policy attendance_select on public.attendance is
  'Teacher: own rows. Admin: same-school rows via is_admin_of_school (BR-23 / TDD §8.4).';

drop policy if exists leave_requests_select on public.leave_requests;
create policy leave_requests_select on public.leave_requests
  for select using (
    teacher_id = auth.uid()
    or public.is_admin_of_school(
      auth.uid(),
      (select p.school_id from public.profiles p where p.id = leave_requests.teacher_id)
    )
  );

-- PG15+: invoker RLS so the view cannot bypass attendance/profiles policies.
do $$
begin
  execute 'alter view public.v_attendance_admin set (security_invoker = true)';
exception
  when others then
    raise notice 'Could not set security_invoker on v_attendance_admin: %', sqlerrm;
end $$;
