-- 0013_mviews.sql
-- Materialized view for per-teacher monthly statistics.
-- Per TDD §7.8. Optional scale path; MVP can compute on the fly.

create materialized view if not exists public.mv_monthly_stats as
select
  school_id,
  teacher_id,
  date_trunc('month', attendance_date)::date as month,
  count(*) filter (where status in ('present','checked_out') and not is_late) as present_cnt,
  count(*) filter (where is_late) as late_cnt,
  count(*) filter (where status = 'auto_checkout') as auto_cnt,
  count(*) filter (where processing_status = 'failed_location') as failed_loc_cnt
from public.attendance
group by school_id, teacher_id, date_trunc('month', attendance_date);

create unique index if not exists uq_mv_monthly_stats
  on public.mv_monthly_stats(school_id, teacher_id, month);

comment on materialized view public.mv_monthly_stats is
  'Per-teacher monthly aggregates. Refresh via pg_cron (M7).';
