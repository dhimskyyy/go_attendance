-- 0009_rls_enable.sql
-- Enable RLS on all user tables (deny-by-default).
-- Per PRD §5.1, §13.3 and TDD §8.4.

alter table public.profiles       enable row level security;
alter table public.attendance      enable row level security;
alter table public.notifications   enable row level security;
alter table public.holidays        enable row level security;
alter table public.leave_requests  enable row level security;
