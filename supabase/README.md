# Supabase Backend

This directory holds the full Supabase configuration: SQL migrations, Edge
Functions, and seed data. Applying the migrations in numeric order yields a
fully functional backend for the Go Attendance mobile app.

## Directory Layout

```
supabase/
├── migrations/        # Forward-only SQL migrations (0001..0015)
├── functions/         # Edge Functions (Deno/TypeScript) — wired in M6+
└── seed/              # Idempotent seed data
```

## Migrations

| File | Purpose |
|---|---|
| `0001_schools.sql` | Schools table + index. |
| `0002_profiles.sql` | Profiles table + indexes. |
| `0003_attendance.sql` | Attendance + unique `(teacher_id, attendance_date)`. |
| `0004_notifications.sql` | Notifications feed. |
| `0005_holidays.sql` | Holidays per school. |
| `0006_leave_requests.sql` | Future-ready leave requests. |
| `0007_triggers.sql` | `set_updated_at`, `derive_attendance_status`, `compute_working_duration`. |
| `0008_handle_new_user.sql` | Auth → profiles bootstrap. |
| `0009_rls_enable.sql` | Enable RLS on every user table. |
| `0010_rls_policies.sql` | All RLS policies (idempotent). |
| `0011_rpc_checkin_checkout.sql` | `rpc_submit_check_in`, `rpc_submit_check_out`. |
| `0012_views.sql` | `v_attendance_admin` view. |
| `0013_mviews.sql` | `mv_monthly_stats` materialized view. |
| `0014_storage_buckets.sql` | Buckets + storage RLS. |
| `0015_cron.sql` | pg_cron schedule (commented until M6). |

## Server-Authoritative Invariants

The following rules are enforced **only in the database**, never trusted from
the client (PRD §4 / §13):

- **Time gates** (06:00, 07:15, 16:00): enforced in `rpc_submit_check_in` /
  `rpc_submit_check_out` and in the `derive_attendance_status` trigger.
- **Late flag**: computed in the trigger from server time in the school tz.
- **Geofence**: `processing_status` is set by the trigger based on `distance_m`
  vs `schools.allowed_radius_m`.
- **Duplicate prevention**: `UNIQUE (teacher_id, attendance_date)`.
- **One row per day**: check-out updates the same row via
  `rpc_submit_check_out`.
- **Role**: read from `profiles.role`, enforced by RLS policies.

## Local Application

```bash
supabase db reset                  # Wipe + re-apply all migrations
supabase db push                   # Apply to remote
supabase functions deploy <name>   # Deploy a single Edge Function
```
