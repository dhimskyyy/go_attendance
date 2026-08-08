-- 0004_notifications.sql
-- Notifications feed per user.
-- Per PRD §12.5 and TDD §7.4.

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in
    ('attendance_success','late_attendance','outside_radius',
     'checkout_reminder','auto_checkout','system_announcement')),
  title text not null,
  body text,
  related_attendance_id uuid references public.attendance(id) on delete set null,
  is_read boolean default false,
  created_at timestamptz default now()
);

create index if not exists idx_notifications_user_read
  on public.notifications(user_id, is_read);
create index if not exists idx_notifications_created
  on public.notifications(created_at);

comment on table public.notifications is
  'Per-user notification feed; reads via RLS, writes via service role.';
