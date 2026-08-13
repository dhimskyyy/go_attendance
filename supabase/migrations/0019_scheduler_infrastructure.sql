-- 0019_scheduler_infrastructure.sql
-- M6: Edge Function Scheduler infrastructure with Supabase Vault secrets.
-- Per PRD §12.8 / BR-29 / BR-30, TDD §8.9, AGENTS.md §6 (M6).
--
-- Does not hardcode project URL or service-role / scheduler keys.
-- Cron reads them from Vault at runtime (see deploy prerequisites at bottom).

-- ============================================================
-- SECTION 1: Extensions (conditional — do not fail local/dev without them)
-- ============================================================

do $$
begin
  create extension if not exists pg_cron with schema pg_catalog;
exception
  when insufficient_privilege or undefined_file then
    raise notice 'pg_cron not available in this environment; cron job will be skipped.';
  when others then
    raise notice 'pg_cron not created (%). Cron job will be skipped.', sqlerrm;
end $$;

do $$
begin
  create extension if not exists pg_net with schema extensions;
exception
  when insufficient_privilege or undefined_file then
    raise notice 'pg_net not available in this environment; scheduler HTTP call will no-op until enabled.';
  when others then
    raise notice 'pg_net not created (%). Enable pg_net before relying on cron HTTP.', sqlerrm;
end $$;

-- Vault is platform-managed on hosted Supabase (supabase_vault).
-- Local/CLI may not have it; helpers degrade to NULL rather than abort migrate.

-- ============================================================
-- SECTION 2: Idempotency table
-- ============================================================
-- Dedupe keys:
--   checkout_reminder: one row per (attendance, type, school-local date, 15-min cycle)
--   auto_checkout:     one row per (attendance, type, school-local closure date, cycle)
-- cycle_key is the school-local slot, e.g. '20:00' / '20:15' or 'auto-04:00'.

create table if not exists public.scheduler_notification_log (
  id uuid primary key default gen_random_uuid(),
  attendance_id uuid not null references public.attendance(id) on delete cascade,
  notification_type text not null
    check (notification_type in ('checkout_reminder', 'auto_checkout')),
  school_id uuid not null references public.schools(id) on delete cascade,
  notification_date date not null,
  cycle_key text not null,
  created_at timestamptz default now(),
  constraint uq_scheduler_log_attendance_type_cycle
    unique (attendance_id, notification_type, notification_date, cycle_key)
);

create index if not exists idx_scheduler_log_date_type
  on public.scheduler_notification_log(notification_date, notification_type);
create index if not exists idx_scheduler_log_school
  on public.scheduler_notification_log(school_id, notification_date);
create index if not exists idx_scheduler_log_attendance
  on public.scheduler_notification_log(attendance_id);

comment on table public.scheduler_notification_log is
  'Scheduler dedupe log. Unique per attendance + type + school-local date + cycle_key (15-min reminder slot or auto-checkout marker). Service-role / Edge Function only.';
comment on column public.scheduler_notification_log.cycle_key is
  'School-local cycle id: HH:MM floored to 15 min for checkout_reminder; fixed token e.g. auto-04:00 for auto_checkout.';
comment on column public.scheduler_notification_log.notification_date is
  'School-local calendar date of the cycle (attendance day for reminders; closure date for auto_checkout).';

-- ============================================================
-- SECTION 3: RLS — enable in same file; no usable client policies
-- ============================================================

alter table public.scheduler_notification_log enable row level security;

-- Explicit deny-all for authenticated/anon. service_role bypasses RLS.
drop policy if exists scheduler_notification_log_select on public.scheduler_notification_log;
create policy scheduler_notification_log_select
  on public.scheduler_notification_log
  for select
  using (false);

drop policy if exists scheduler_notification_log_insert on public.scheduler_notification_log;
create policy scheduler_notification_log_insert
  on public.scheduler_notification_log
  for insert
  with check (false);

drop policy if exists scheduler_notification_log_update on public.scheduler_notification_log;
create policy scheduler_notification_log_update
  on public.scheduler_notification_log
  for update
  using (false);

drop policy if exists scheduler_notification_log_delete on public.scheduler_notification_log;
create policy scheduler_notification_log_delete
  on public.scheduler_notification_log
  for delete
  using (false);

comment on policy scheduler_notification_log_select on public.scheduler_notification_log is
  'Deny-all SELECT for JWT roles; service_role bypasses RLS.';
comment on policy scheduler_notification_log_insert on public.scheduler_notification_log is
  'Deny-all INSERT for JWT roles; service_role bypasses RLS.';

revoke all on table public.scheduler_notification_log from public, anon, authenticated;
grant all on table public.scheduler_notification_log to service_role;

-- ============================================================
-- SECTION 4: Vault helpers (not exposed to PostgREST clients)
-- ============================================================

create or replace function public.vault_is_available()
returns boolean
language sql
security definer
set search_path = public, pg_temp
as $$
  select exists (select 1 from pg_extension where extname = 'supabase_vault');
$$;

comment on function public.vault_is_available() is
  'True when supabase_vault is installed. Internal; not granted to clients.';

create or replace function public.vault_get_secret(p_secret_name text)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_secret text;
begin
  if not public.vault_is_available() then
    return null;
  end if;

  begin
    execute
      'select decrypted_secret from vault.decrypted_secrets where name = $1 limit 1'
      into v_secret
      using p_secret_name;
    return v_secret;
  exception
    when undefined_table or invalid_schema_name then
      return null;
    when others then
      raise notice 'vault_get_secret(%) failed: %', p_secret_name, sqlerrm;
      return null;
  end;
end;
$$;

comment on function public.vault_get_secret(text) is
  'Reads vault.decrypted_secrets by name. Returns NULL if Vault/secret missing. Internal.';

-- Project URL secret names (first hit wins):
--   go_attendance_project_url | project_url | SUPABASE_URL
-- Scheduler auth secret names (first hit wins):
--   go_attendance_scheduler_secret | scheduler_secret | SUPABASE_SERVICE_ROLE_KEY
-- Optional full function URL override:
--   go_attendance_scheduler_url | scheduler_url

create or replace function public.get_scheduler_url()
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_url text;
  v_project_url text;
begin
  v_url := coalesce(
    public.vault_get_secret('go_attendance_scheduler_url'),
    public.vault_get_secret('scheduler_url')
  );
  if v_url is not null and length(trim(v_url)) > 0 then
    return trim(trailing '/' from v_url);
  end if;

  v_project_url := coalesce(
    public.vault_get_secret('go_attendance_project_url'),
    public.vault_get_secret('project_url'),
    public.vault_get_secret('SUPABASE_URL')
  );

  if v_project_url is null or length(trim(v_project_url)) = 0 then
    raise exception 'VAULT_MISSING_PROJECT_URL'
      using hint = 'Store project URL in Vault as go_attendance_project_url (or project_url / SUPABASE_URL).';
  end if;

  return format('%s/functions/v1/attendance-scheduler', trim(trailing '/' from v_project_url));
end;
$$;

comment on function public.get_scheduler_url() is
  'Builds attendance-scheduler URL from Vault project URL (or optional full-URL override).';

create or replace function public.get_scheduler_secret()
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_secret text;
begin
  v_secret := coalesce(
    public.vault_get_secret('go_attendance_scheduler_secret'),
    public.vault_get_secret('scheduler_secret'),
    public.vault_get_secret('SUPABASE_SERVICE_ROLE_KEY')
  );

  if v_secret is null or length(trim(v_secret)) = 0 then
    raise exception 'VAULT_MISSING_SCHEDULER_SECRET'
      using hint = 'Store scheduler bearer in Vault as go_attendance_scheduler_secret (or scheduler_secret / SUPABASE_SERVICE_ROLE_KEY).';
  end if;

  return v_secret;
end;
$$;

comment on function public.get_scheduler_secret() is
  'Returns scheduler Authorization bearer from Vault. Internal; never grant to anon/authenticated.';

-- ============================================================
-- SECTION 5: Cron invoker (net.http_post, no hardcoded secrets)
-- ============================================================

create or replace function public.call_attendance_scheduler()
returns bigint
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_request_id bigint;
begin
  if not exists (select 1 from pg_extension where extname = 'pg_net') then
    raise notice 'pg_net not installed; skipping attendance-scheduler HTTP call.';
    return null;
  end if;

  select net.http_post(
    url := public.get_scheduler_url(),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', format('Bearer %s', public.get_scheduler_secret())
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 30000
  )
  into v_request_id;

  return v_request_id;
exception
  when others then
    raise notice 'call_attendance_scheduler failed: %', sqlerrm;
    return null;
end;
$$;

comment on function public.call_attendance_scheduler() is
  'pg_cron target: POST attendance-scheduler using Vault URL + scheduler secret. No hardcoded credentials.';

-- ============================================================
-- SECTION 6: pg_cron every 15 minutes (idempotent reschedule)
-- ============================================================

do $$
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    raise notice 'pg_cron not available; attendance-scheduler job not scheduled.';
    return;
  end if;

  if to_regclass('cron.job') is not null then
    perform cron.unschedule(j.jobid)
    from cron.job j
    where j.jobname = 'attendance-scheduler';
  end if;

  perform cron.schedule(
    'attendance-scheduler',
    '*/15 * * * *',
    $cron$select public.call_attendance_scheduler();$cron$
  );
exception
  when others then
    raise notice 'Could not schedule attendance-scheduler cron: %', sqlerrm;
end $$;

-- ============================================================
-- SECTION 7: Dedupe helpers for the Edge Function (service_role)
-- ============================================================

create or replace function public.has_scheduler_notification(
  p_attendance_id uuid,
  p_notification_type text,
  p_notification_date date,
  p_cycle_key text
)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
    from public.scheduler_notification_log
    where attendance_id = p_attendance_id
      and notification_type = p_notification_type
      and notification_date = p_notification_date
      and cycle_key = p_cycle_key
  );
$$;

comment on function public.has_scheduler_notification(uuid, text, date, text) is
  'True if this attendance already has a log row for type + school-local date + cycle.';

create or replace function public.log_scheduler_notification(
  p_attendance_id uuid,
  p_notification_type text,
  p_school_id uuid,
  p_notification_date date,
  p_cycle_key text
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.scheduler_notification_log (
    attendance_id,
    notification_type,
    school_id,
    notification_date,
    cycle_key
  ) values (
    p_attendance_id,
    p_notification_type,
    p_school_id,
    p_notification_date,
    p_cycle_key
  );
  return true;
exception
  when unique_violation then
    return false;
end;
$$;

comment on function public.log_scheduler_notification(uuid, text, uuid, date, text) is
  'Inserts a dedupe row. Returns false if (attendance, type, date, cycle) already exists.';

-- Lock down functions: clients must not read Vault or write the log.
revoke all on function public.vault_is_available() from public, anon, authenticated;
revoke all on function public.vault_get_secret(text) from public, anon, authenticated;
revoke all on function public.get_scheduler_url() from public, anon, authenticated;
revoke all on function public.get_scheduler_secret() from public, anon, authenticated;
revoke all on function public.call_attendance_scheduler() from public, anon, authenticated;
revoke all on function public.has_scheduler_notification(uuid, text, date, text) from public, anon, authenticated;
revoke all on function public.log_scheduler_notification(uuid, text, uuid, date, text) from public, anon, authenticated;

grant execute on function public.vault_is_available() to postgres, service_role;
grant execute on function public.vault_get_secret(text) to postgres, service_role;
grant execute on function public.get_scheduler_url() to postgres, service_role;
grant execute on function public.get_scheduler_secret() to postgres, service_role;
grant execute on function public.call_attendance_scheduler() to postgres, service_role;
grant execute on function public.has_scheduler_notification(uuid, text, date, text) to postgres, service_role;
grant execute on function public.log_scheduler_notification(uuid, text, uuid, date, text) to postgres, service_role;

-- ============================================================
-- Deploy prerequisites (apply BEFORE relying on cron ticks)
-- ============================================================
-- 1. Hosted project: Dashboard → Database → Extensions → enable pg_cron and pg_net
--    (pg_cron is typically Dashboard-only / Pro+; local: config.toml [db.migrations] / extra extensions).
-- 2. Enable Vault (supabase_vault) — default on hosted Supabase.
-- 3. Store secrets (SQL as postgres / Vault UI). Do not commit values:
--      select vault.create_secret('<https://<ref>.supabase.co>', 'go_attendance_project_url');
--      select vault.create_secret('<service_role_or_function_bearer>', 'go_attendance_scheduler_secret');
--    Optional full URL override instead of composing /functions/v1/attendance-scheduler:
--      select vault.create_secret('https://<ref>.functions.supabase.co/attendance-scheduler', 'go_attendance_scheduler_url');
--    Accepted aliases: project_url | SUPABASE_URL ; scheduler_secret | SUPABASE_SERVICE_ROLE_KEY.
-- 4. Deploy Edge Function `attendance-scheduler` (verify JWT / bearer matches the Vault secret).
-- 5. Apply this migration (or re-run cron.schedule after secrets exist).
-- 6. Confirm: select * from cron.job where jobname = 'attendance-scheduler';
--    Failed HTTP: select * from net._http_response order by id desc limit 20;
-- 7. Edge Function writes reminders/auto-checkout then calls
--    log_scheduler_notification(...) (or inserts the log row) so re-ticks do not duplicate.
