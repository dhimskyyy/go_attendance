-- 0015_cron.sql
-- pg_cron schedule for the attendance-scheduler Edge Function.
-- Per TDD §8.9. Runs every 15 minutes; the function decides what to do per
-- school timezone (reminders 20:00-04:00; auto check-out at 04:00).

-- The Edge Function URL and service-role bearer token are project-specific.
-- Replace the placeholders before applying this migration in a real project.

-- select cron.schedule(
--   'attendance-scheduler',
--   '*/15 * * * *',
--   $$ select net.http_post(
--        url := 'https://<project-ref>.functions.supabase.co/attendance-scheduler',
--        headers := '{"Authorization":"Bearer <service_role_key>"}'
--      ) $$
-- );

-- Until the Edge Function is implemented (M6), the schedule is intentionally
-- left commented so applying the migration does not invoke a non-existent
-- endpoint. M6 will add a follow-up migration with the real URL/key.

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    COMMENT ON EXTENSION pg_cron IS 'pg_cron powers the attendance scheduler (M6 wiring).';
  END IF;
END $$;