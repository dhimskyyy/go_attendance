-- 0018_history_index.sql
-- Add composite index for history list queries.
-- Per PRD §17.3 and AGENTS.md §6.

create index if not exists idx_attendance_history_for_teacher
  on public.attendance(teacher_id, attendance_date desc);

comment on index idx_attendance_history_for_teacher is
  'Composite index to accelerate history list queries (by teacher, newest first).';
