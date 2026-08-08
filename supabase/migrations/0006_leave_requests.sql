-- 0006_leave_requests.sql
-- Leave requests table (future-ready).
-- Per PRD §12.7 and TDD §7.4.

create table if not exists public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('sick','permission','other')),
  start_date date not null,
  end_date date not null,
  reason text,
  status text default 'pending' check (status in ('pending','approved','rejected')),
  reviewed_by uuid references public.profiles(id),
  created_at timestamptz default now()
);

create index if not exists idx_leave_teacher on public.leave_requests(teacher_id);
create index if not exists idx_leave_status on public.leave_requests(status);

comment on table public.leave_requests is
  'Future-ready: leave/permission requests. Not wired into MVP flows.';
