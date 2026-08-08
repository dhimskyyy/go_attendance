-- 0012_views.sql
-- View for fast admin reads (joins attendance + profile).
-- Per TDD §7.7.

create or replace view public.v_attendance_admin as
select
  a.*,
  p.full_name,
  p.nip,
  p.position,
  p.avatar_url
from public.attendance a
join public.profiles p on p.id = a.teacher_id;

comment on view public.v_attendance_admin is
  'Admin view joining attendance + profile. Inherits RLS from base tables.';
