# Go Attendance — Development Roadmap (`roadmap.md`)

**Project:** Go Attendance
**Platform:** Flutter (iOS-first) · **Backend:** Supabase (PostgreSQL, Auth, Storage, Realtime, Edge Functions)
**Architecture:** Clean Architecture (feature-first) · **State:** Riverpod · **Navigation:** GoRouter · **Offline:** Hive · **Secure storage:** Flutter Secure Storage
**Document Version:** 1.0 · **Status:** Master Execution Plan
**Source of truth:** Go Attendance PRD v1.0 + TDD v1.0 (this roadmap does not redefine requirements)
**Audience:** Human developers and AI coding agents (Claude Code, Cursor, Windsurf, GitHub Copilot, Codex, OpenCode)

> This roadmap transforms the PRD and TDD into an executable, incremental plan. It reuses the milestone structure defined in the TDD (M0–M8) and the business rules from the PRD (time windows, geofence, dual-status model, one-row-per-day, server authority). Every milestone leaves the app **runnable**. Where the PRD/TDD already decided something, this document only sequences it.

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Development Principles](#2-development-principles)
3. [Project Phases](#3-project-phases)
4. [Milestones](#4-milestones)
5. [Feature Breakdown](#5-feature-breakdown)
6. [Sprint Planning](#6-sprint-planning)
7. [Technical Tasks](#7-technical-tasks)
8. [Feature Dependency Graph](#8-feature-dependency-graph)
9. [Development Order](#9-development-order)
10. [Database Roadmap](#10-database-roadmap)
11. [Supabase Roadmap](#11-supabase-roadmap)
12. [UI Roadmap](#12-ui-roadmap)
13. [Testing Roadmap](#13-testing-roadmap)
14. [Quality Gates](#14-quality-gates)
15. [Release Plan](#15-release-plan)
16. [Risk Register](#16-risk-register)
17. [Future Roadmap](#17-future-roadmap)
18. [AI Agent Execution Plan](#18-ai-agent-execution-plan)
- [Appendix A — Master Milestone Checklist](#appendix-a--master-milestone-checklist)
- [Appendix B — Progress Tracking Tables](#appendix-b--progress-tracking-tables)

---

## 1. Project Overview

### 1.1 Project Objective

Go Attendance is an iOS-first teacher attendance application that validates each attendance event with **three factors**: GPS geofencing, ML Kit face detection (with liveness gating), and server-enforced time-window rules. The backend is Supabase only — PostgreSQL (with RLS, triggers, functions), Auth, Storage, Realtime, and Edge Functions — with no custom server. The objective of this roadmap is to deliver that system from an empty repository to a production App Store release, incrementally, with a runnable app at every milestone boundary.

### 1.2 Development Philosophy

The guiding philosophy is **foundation-first, server-authoritative, vertically-sliced delivery**. We build the database, security, and app skeleton before any feature, because every feature depends on the schema and RLS being correct. We then deliver features as vertical slices (domain → data → presentation → tests) so each milestone produces working, demonstrable behavior rather than disconnected layers. Any rule that affects integrity — time-based status, geofence validity, role — is enforced in PostgreSQL/Edge Functions and only mirrored on the client for responsiveness, exactly as the TDD specifies.

### 1.3 Development Strategy

The strategy couples the TDD's milestone plan (M0–M8) with a sprint cadence. Each phase maps to one or more milestones; each milestone maps to one or two sprints. The critical path runs Foundation → Auth → Home/Location → Check-In (the core value) → Check-Out → supporting features → server scheduler → Admin → hardening. Admin is intentionally late because it consumes attendance data that earlier milestones produce, and the scheduler (Edge Function) is sequenced right after check-out so auto-checkout and reminders operate on real records.

### 1.4 Incremental Delivery Approach

```mermaid
flowchart LR
    F[Foundation<br/>runnable skeleton] --> A[Auth<br/>login works]
    A --> H[Home+GPS<br/>status + distance]
    H --> CI[Check-In<br/>core value]
    CI --> CO[Check-Out<br/>full day cycle]
    CO --> S[Supporting<br/>history/notif/profile]
    S --> SCH[Scheduler<br/>reminders/auto-checkout]
    SCH --> AD[Admin<br/>oversight]
    AD --> HARD[Hardening<br/>offline/perf/a11y/release]
    style CI fill:#fff7e6,stroke:#e0a44a
    style F fill:#eef6ff,stroke:#4a90d9
    style HARD fill:#eefaf0,stroke:#3aa76d
```

Each box is a shippable increment. After M3 (Check-In) the app already delivers its central promise; everything after either completes the daily cycle, adds oversight, or hardens the product. This ordering front-loads value and de-risks the hardest integration (location + face + server derivation) early.

---

## 2. Development Principles

These principles are binding for both humans and AI agents. They are derived directly from the TDD's architectural constraints and coding rules.

1. **Build from the foundation upward.** No feature work begins until M0 (migrations, RLS, buckets, app skeleton, DI, routing, theme) is complete and verified. The schema and security are the ground everything stands on.
2. **Complete one feature before starting a dependent feature.** A feature is "complete" only when it satisfies its Definition of Done (§4) — not when the happy path renders. Dependent features assume the contracts of completed ones.
3. **Every milestone must be testable and runnable.** The app compiles, launches, and demonstrates the milestone's behavior at every boundary. No milestone leaves `main` in a broken state.
4. **Never break existing functionality.** Regression tests and the quality gates (§14) run on every PR. A change that breaks a prior milestone's acceptance criteria is a blocker.
5. **Follow Clean Architecture strictly.** The Dependency Rule holds: domain imports nothing outward; SDKs live only in `services/`; presentation reaches data only through providers; no cross-feature imports except via domain/shared.
6. **Follow the TDD strictly.** Do not substitute libraries (no Bloc, no Navigator 1.0, no custom backend), do not invent schema, and do not move business rules off the server. When the TDD and a convenient shortcut conflict, the TDD wins.
7. **Server decides integrity.** Time/geofence/role/status outcomes are derived by triggers, RPCs, and RLS. The client proposes advisory values and re-reads the server's truth.
8. **Typed failures, explicit states.** Use cases return `Either<Failure, T>`; every screen implements loading/empty/success/error. No swallowed exceptions.
9. **Security is not deferred.** Every new table ships with RLS enabled and a policy test in the same PR. Secrets come only from `--dart-define`; the service-role key never touches the client.
10. **Small, reviewable increments.** Conventional Commits, single-purpose PRs, green CI, and the §14 checklist on every merge.

```mermaid
mindmap
  root((Principles))
    Foundation first
    One feature at a time
    Always runnable
    No regressions
    Clean Architecture
    TDD is law
    Server authority
    Typed failures
    Security in-PR
    Small increments
```

---

## 3. Project Phases

The project is divided into eight phases (P0–P7) that map onto the TDD milestones M0–M8. Each phase states purpose, expected outcome, dependencies, deliverables, and success criteria.

### Phase 0 — Project Foundation (maps to M0)

- **Purpose:** establish the backend schema, security, and a runnable Flutter skeleton so all later work has solid ground.
- **Expected outcome:** migrations applied; RLS on every table; storage buckets created; app boots to Splash → Login with DI, routing, and theme wired.
- **Dependencies:** none (entry point).
- **Deliverables:** ordered migrations `0001–0015`, RLS policies + two-user RLS tests, storage buckets + policies, `bootstrap.dart`, `app.dart`, `core/` (config, error, router, theme, constants), `services/` interfaces, folder scaffold per TDD §3.
- **Success criteria:** `flutter analyze` clean; app launches; RLS tests pass (teacher isolation + admin same-school read); a seeded school and admin exist.

### Phase 1 — Authentication (maps to M1)

- **Purpose:** identity and role resolution, the gate for every other feature.
- **Expected outcome:** register, login, forgot-password, session restore, logout; role-based redirect.
- **Dependencies:** P0 (profiles table, RLS, router, `AuthRepository` contract).
- **Deliverables:** auth domain/data/presentation slices; `currentProfileProvider`; guarded routes; secure token storage.
- **Success criteria:** a teacher and an admin can log in and land in the correct role space; session survives restart; logout clears the Keychain; auth acceptance criteria (PRD) pass.

### Phase 2 — Core Attendance (maps to M2 + M3 + M4)

- **Purpose:** the product's core — Home with live status/GPS, Check-In (location + face + server derivation), and Check-Out (16:00 gate + duration).
- **Expected outcome:** a teacher completes a full daily cycle; server derives status and processing_status; duplicates blocked by the DB; out-of-range check-in rejected before persistence.
- **Dependencies:** P1 (identity), P0 (attendance table, triggers, RPCs, buckets), Location/Face/Storage services.
- **Deliverables:** Home; Location + Maps integration; Face verification; Check-In and Check-Out flows; attendance repository/datasources; today/detail providers.
- **Success criteria:** all PRD attendance acceptance criteria pass, including boundary times (06:00/07:15/16:00) and geofence edges (≤1000m allowed; >1000m rejected); evidence photos stored privately.

### Phase 3 — Attendance History (part of M5)

- **Purpose:** let teachers browse and inspect their attendance.
- **Expected outcome:** ranged history (daily/weekly/monthly/yearly), status filter, detail screen with map + evidence.
- **Dependencies:** P2 (attendance data exists).
- **Deliverables:** history + detail slices; pagination; cached first page.
- **Success criteria:** history renders from cache then refresh; detail shows derived status, duration, points, signed photos.

### Phase 4 — Notification System (part of M5 + M6)

- **Purpose:** in-app feed plus the server scheduler that drives reminders and auto check-out.
- **Expected outcome:** realtime notifications feed + badge; `attendance-scheduler` Edge Function running on pg_cron (reminders 20:00–04:00, auto check-out at 04:00).
- **Dependencies:** P2 (attendance + notification tables; open records to act on).
- **Deliverables:** notifications slice; local-notification wiring; `attendance-scheduler` + `broadcast-announcement` functions; cron schedule.
- **Success criteria:** reminders and auto check-out fire idempotently in the school timezone; feed updates in realtime; missed cron ticks self-correct.

### Phase 5 — Admin Dashboard (maps to M7)

- **Purpose:** school-scoped oversight (read-only in MVP).
- **Expected outcome:** dashboard stats, realtime today feed, teacher list/detail, recap, monthly charts.
- **Dependencies:** P2–P4 (attendance data + RLS admin policies).
- **Deliverables:** admin slices; aggregated queries/views; fl_chart panels.
- **Success criteria:** admin sees only same-school data (RLS-enforced); stats/charts match underlying rows; realtime today updates.

### Phase 6 — Polishing / Hardening (maps to M8)

- **Purpose:** production readiness — offline cache, accessibility, performance budgets, error UX, full test coverage.
- **Expected outcome:** cache-first reads with offline banners; a11y labels; perf budgets met; coverage ≥ 70% (engine ~100%).
- **Dependencies:** P1–P5 complete.
- **Deliverables:** Hive caching finalized; empty/error/loading polish; performance passes; regression suite.
- **Success criteria:** all quality gates (§14) green; perf budgets (TDD §16.7) met; no P0/P1 defects open.

### Phase 7 — Production Release (release stages)

- **Purpose:** ship through Alpha → Internal → Beta → RC → Production.
- **Expected outcome:** App Store release with migrations and Edge Functions deployed to prod.
- **Dependencies:** P6 complete; release checklist (TDD §20.10).
- **Deliverables:** signed builds, TestFlight tracks, store listing, deployed backend, tagged release.
- **Success criteria:** RC exit criteria met; store approval; monitoring/alerts live.

```mermaid
graph LR
    P0[P0 Foundation] --> P1[P1 Auth]
    P1 --> P2[P2 Core Attendance]
    P2 --> P3[P3 History]
    P2 --> P4[P4 Notifications+Scheduler]
    P3 --> P5[P5 Admin]
    P4 --> P5
    P5 --> P6[P6 Hardening]
    P6 --> P7[P7 Release]
    style P2 fill:#fff7e6,stroke:#e0a44a
```

---

## 4. Milestones

Milestones reuse the TDD's M0–M8 identifiers. Complexity is S/M/L/XL; duration is indicative developer-effort (a small team or a supervised AI agent) and should be treated as relative sizing, not a commitment.

### M0 — Foundation

- **Milestone ID:** M0
- **Objective:** backend schema + security + runnable app skeleton.
- **Estimated Complexity:** L
- **Estimated Duration:** ~1 sprint
- **Required Dependencies:** none
- **Deliverables:** migrations `0001–0015`; RLS + policies; buckets + storage policies; `bootstrap.dart`, `app.dart`, `core/` (config/error/network/routing/theme/utils/constants), `services/` interfaces, folder scaffold; seed school + admin.
- **Definition of Done:** app boots to Splash→Login; `flutter analyze` clean; RLS two-user tests pass; migrations apply cleanly on a fresh project; secrets via `--dart-define`.
- **Acceptance Criteria:** teacher cannot read another teacher's rows; admin reads same-school rows; unauthenticated client denied by default; buckets private.
- **Potential Risks:** RLS misconfiguration; migration idempotency (`policy already exists`).
- **Mitigation:** `drop policy if exists` before each `create policy`; RLS tests in CI; forward-only numbered migrations.

### M1 — Authentication

- **Milestone ID:** M1
- **Objective:** register/login/forgot/session/logout + role redirect.
- **Estimated Complexity:** M
- **Estimated Duration:** ~1 sprint
- **Required Dependencies:** M0
- **Deliverables:** auth slices; `currentProfileProvider`; router guards; Keychain token storage; `handle_new_user` verified.
- **Definition of Done:** both roles log in and route correctly; session restores after kill; logout clears secure storage; typed auth failures surfaced.
- **Acceptance Criteria:** invalid credentials show inline error; new sign-up creates a `profiles` row with `role='teacher'`; admin (seeded) lands in admin space.
- **Potential Risks:** refresh-token races; role leakage via client.
- **Mitigation:** single-flight refresh; role read from `profiles` + RLS, never trusted from client.

### M2 — Home + Location

- **Milestone ID:** M2
- **Objective:** Home shell with clock, today status (cache-first), live GPS distance vs. school geofence.
- **Estimated Complexity:** M
- **Estimated Duration:** ~1 sprint
- **Required Dependencies:** M1
- **Deliverables:** Home screen; `LocationService` (geolocator) + Google Maps mini-map; `todayAttendanceProvider`; permission flow.
- **Definition of Done:** Home paints cached status then refreshes; distance updates live; permission denial handled with Settings deep link.
- **Acceptance Criteria:** distance readout matches Haversine to school; primary action reflects today's state; offline shows cached status + banner.
- **Potential Risks:** GPS drift; permission denial.
- **Mitigation:** best-of-stream sampling; client gate at 1000m + server re-rejection (`OUT_OF_RANGE`); clear rationale + Settings link.

### M3 — Check-In Engine + Face

- **Milestone ID:** M3
- **Objective:** full check-in orchestration (location → face → upload → RPC → server derivation).
- **Estimated Complexity:** XL
- **Estimated Duration:** ~1–2 sprints
- **Required Dependencies:** M2
- **Deliverables:** `FaceService` (ML Kit + liveness); `StorageService` upload; `rpc_submit_check_in`; check-in providers/screens; success UX.
- **Definition of Done:** server derives `status`/`processing_status`; duplicate blocked by unique index; out-of-range rejected with `OUT_OF_RANGE` (no row created); evidence stored privately; all four UI states.
- **Acceptance Criteria:** boundary tests pass (06:00 allowed; ≤07:15 present; >07:15 late); geofence edges (≤1000m allowed; >1000m rejected); duplicate → friendly block.
- **Potential Risks:** face friction; upload failure mid-flow; spoofing.
- **Mitigation:** tunable thresholds + guidance + retry; atomic RPC (no partial row); server re-derivation + mock flag.

### M4 — Check-Out

- **Milestone ID:** M4
- **Objective:** manual check-out with 16:00 gate and working-duration computation.
- **Estimated Complexity:** M
- **Estimated Duration:** ~1 sprint
- **Required Dependencies:** M3
- **Deliverables:** `rpc_submit_check_out`; check-out providers/screens; duration trigger verified.
- **Definition of Done:** check-out disabled before 16:00 (client) and rejected server-side; duration computed by trigger; status → `checked_out`.
- **Acceptance Criteria:** 15:59 blocked, 16:00 allowed; no check-in → cannot check out; duration correct.
- **Potential Risks:** timezone errors at the gate.
- **Mitigation:** evaluate windows in school tz on server; unit tests at 15:59/16:00.

### M5 — History / Detail / Notifications / Profile

- **Milestone ID:** M5
- **Objective:** teacher-facing supporting features.
- **Estimated Complexity:** L
- **Estimated Duration:** ~1–2 sprints
- **Required Dependencies:** M4
- **Deliverables:** history + detail; realtime notifications feed + badge; profile view/edit/password/avatar.
- **Definition of Done:** ranged history paginates and caches; detail shows evidence via signed URLs; feed updates in realtime; profile edits persist with rollback on failure.
- **Acceptance Criteria:** filters/search work; unread badge accurate; avatar upload restricted to own prefix.
- **Potential Risks:** signed-URL access control; realtime disconnects.
- **Mitigation:** admin/owner checks for signed URLs; auto-reconnect + refetch latest page.

### M6 — Scheduler (Edge Function)

- **Milestone ID:** M6
- **Objective:** server-driven reminders and auto check-out.
- **Estimated Complexity:** M
- **Estimated Duration:** ~1 sprint
- **Required Dependencies:** M4 (open records), M5 (notifications table in active use)
- **Deliverables:** `attendance-scheduler` + `broadcast-announcement`; pg_cron schedule; idempotent dedupe.
- **Definition of Done:** reminders fire 20:00→04:00 every 15 min (deduped); auto check-out at 04:00 sets `auto_checkout` + duration; runs are idempotent and catch-up-capable.
- **Acceptance Criteria:** re-invoking a tick does not duplicate; auto check-out only affects open rows; per-school timezone respected.
- **Potential Risks:** missed cron run; duplicate notifications.
- **Mitigation:** frequent cadence + catch-up logic; dedupe key/`last_reminder_at`.

### M7 — Admin

- **Milestone ID:** M7
- **Objective:** school-scoped oversight (read-only MVP).
- **Estimated Complexity:** L
- **Estimated Duration:** ~1–2 sprints
- **Required Dependencies:** M5 (data), M6 (complete records)
- **Deliverables:** dashboard, today (realtime), teacher list/detail, recap, statistics (fl_chart); `v_attendance_admin` / stats.
- **Definition of Done:** admin sees only same-school data; stats match rows; realtime today updates; lists paginate.
- **Acceptance Criteria:** RLS blocks cross-school; charts reconcile with recap; search/filter work.
- **Potential Risks:** heavy aggregate queries.
- **Mitigation:** indexed queries; optional materialized view for monthly stats.

### M8 — Hardening

- **Milestone ID:** M8
- **Objective:** offline cache, accessibility, performance, error UX, coverage.
- **Estimated Complexity:** L
- **Estimated Duration:** ~1–2 sprints
- **Required Dependencies:** M1–M7
- **Deliverables:** finalized Hive caching; a11y labels + contrast; perf tuning; regression suite; empty/error polish.
- **Definition of Done:** all §14 gates green; perf budgets (TDD §16.7) met; coverage ≥ 70% (engine ~100%); no open P0/P1.
- **Acceptance Criteria:** cold start ≤ 3s; check-in ≤ 20s median; offline reads work with banners; screen-reader labels present.
- **Potential Risks:** perf regressions late.
- **Mitigation:** perf checks throughout; `select`/`const`/`RepaintBoundary` discipline from M2 onward.

### Milestone Timeline (Gantt)

```mermaid
gantt
    title Go Attendance — Milestone Timeline (relative)
    dateFormat  YYYY-MM-DD
    axisFormat  %m/%d
    section Foundation
    M0 Foundation           :m0, 2025-01-06, 10d
    section Identity
    M1 Authentication       :m1, after m0, 8d
    section Core Attendance
    M2 Home + Location      :m2, after m1, 8d
    M3 Check-In + Face      :m3, after m2, 14d
    M4 Check-Out            :m4, after m3, 6d
    section Supporting
    M5 History/Notif/Profile:m5, after m4, 12d
    M6 Scheduler            :m6, after m4, 6d
    section Oversight
    M7 Admin                :m7, after m5, 12d
    section Hardening
    M8 Hardening + Release  :m8, after m7, 12d
```

---

## 5. Feature Breakdown

For each feature: priority (P0 critical path, P1 important, P2 nice-to-have), dependency, effort, implementation order, testing requirements, required packages, required tables, required Supabase features.

### 5.1 Authentication

- **Priority:** P0
- **Dependency:** M0 schema/RLS
- **Effort:** M
- **Implementation order:** domain (entities, `AuthRepository`, use cases) → data (datasource, impl) → presentation (providers, login/register/forgot) → tests
- **Testing:** use-case unit tests; repository failure mapping; widget tests for form states; RLS "own profile" test
- **Packages:** `supabase_flutter`, `flutter_riverpod`, `go_router`, `flutter_secure_storage`
- **Tables:** `profiles` (+ `auth.users` trigger)
- **Supabase:** Auth (email/password), `handle_new_user` trigger, RLS

### 5.2 Home + Location

- **Priority:** P0
- **Dependency:** Auth
- **Effort:** M
- **Implementation order:** `LocationService` → `schoolProvider` → Home providers → Home UI (clock, status card, GPS, map)
- **Testing:** Haversine unit tests; permission-denied widget test; cache-first read test
- **Packages:** `geolocator`, `google_maps_flutter`, `connectivity_plus`, `hive`
- **Tables:** `schools`, `attendance` (today read)
- **Supabase:** RLS reads; Realtime (optional for today)

### 5.3 Check-In (core)

- **Priority:** P0
- **Dependency:** Home + Location, Face, Storage
- **Effort:** XL
- **Implementation order:** `FaceService` → `StorageService` → `rpc_submit_check_in` → repository/datasource → controller/providers → screens
- **Testing:** status-derivation boundary tests; geofence edge tests; duplicate mapping; upload-failure path; integration happy path
- **Packages:** `google_mlkit_face_detection`, `camera`, `geolocator`, `supabase_flutter`
- **Tables:** `attendance`, `schools`, `holidays`
- **Supabase:** Storage (`attendance-photos`), RPC, triggers, RLS

### 5.4 Check-Out

- **Priority:** P0
- **Dependency:** Check-In
- **Effort:** M
- **Implementation order:** `rpc_submit_check_out` → repository/datasource update → providers → screens
- **Testing:** 16:00 gate tests; duration trigger test; no-checkin guard
- **Packages:** as Check-In
- **Tables:** `attendance`
- **Supabase:** RPC, duration trigger, RLS

### 5.5 History + Detail

- **Priority:** P1
- **Dependency:** Check-In/Out data
- **Effort:** M
- **Implementation order:** `getHistory`/`getDetail` use cases → datasource (paginated) → providers (family by range) → screens
- **Testing:** pagination unit tests; range filter; detail render
- **Packages:** `hive`, `cached_network_image`, `google_maps_flutter`
- **Tables:** `attendance`
- **Supabase:** RLS reads; signed URLs for photos

### 5.6 Notifications

- **Priority:** P1
- **Dependency:** attendance + scheduler
- **Effort:** M
- **Implementation order:** realtime datasource → `notificationsProvider` (stream) → local notifications → UI + badge
- **Testing:** unread-count derivation; mark-read optimistic rollback
- **Packages:** `supabase_flutter` (realtime), `flutter_local_notifications`
- **Tables:** `notifications`
- **Supabase:** Realtime, RLS, Edge Functions (writers)

### 5.7 Profile

- **Priority:** P1
- **Dependency:** Auth
- **Effort:** S–M
- **Implementation order:** `ProfileRepository` → datasource → providers → view/edit/password/avatar
- **Testing:** update rollback; password validation
- **Packages:** `supabase_flutter`, storage
- **Tables:** `profiles`
- **Supabase:** Storage (`avatars`), RLS, Auth (password)

### 5.8 Admin Dashboard

- **Priority:** P1
- **Dependency:** attendance data + admin RLS
- **Effort:** L
- **Implementation order:** `AdminRepository` (scoped queries) → providers → dashboard/today/list/detail/recap/stats
- **Testing:** RLS same-school tests; aggregate correctness; realtime today
- **Packages:** `fl_chart`, `supabase_flutter`
- **Tables:** `attendance`, `profiles` (+ views/mviews)
- **Supabase:** RLS, Realtime, views/materialized views

### 5.9 Settings

- **Priority:** P2
- **Dependency:** none beyond skeleton
- **Effort:** S
- **Implementation order:** `settingsProvider` (Hive) → screen
- **Testing:** persistence test
- **Packages:** `hive`
- **Tables:** none
- **Supabase:** none

### 5.10 Feature Priority Matrix

| Feature | Priority | Critical path? | Milestone |
|---|---|---|---|
| Authentication | P0 | yes | M1 |
| Home + Location | P0 | yes | M2 |
| Check-In | P0 | yes | M3 |
| Check-Out | P0 | yes | M4 |
| History + Detail | P1 | no | M5 |
| Notifications | P1 | no | M5/M6 |
| Profile | P1 | no | M5 |
| Scheduler | P0 (server) | yes for rules | M6 |
| Admin | P1 | no | M7 |
| Settings | P2 | no | M5/M8 |

---

## 6. Sprint Planning

Sprints are logical units, not calendar-locked. Each sprint has a goal, features, technical tasks, testing tasks, review tasks, and deliverables. A supervised AI agent may complete a sprint faster than a human team; the structure matters more than the duration.

### Sprint 0 — Foundation (M0)

- **Goal:** runnable skeleton + secured backend.
- **Features:** none user-facing; infrastructure only.
- **Technical tasks:** create repo, `pubspec.yaml`, folder scaffold (TDD §3), `bootstrap.dart`/`app.dart`, `core/` (env, error, router, theme, constants), `services/` interfaces; author migrations `0001–0015`; enable RLS + policies; create buckets + storage policies; seed school + admin.
- **Testing tasks:** RLS two-user tests; migration re-run idempotency; analyzer/format gates in CI.
- **Review tasks:** verify Dependency Rule scaffolding; confirm no secrets committed.
- **Deliverables:** app boots to Splash→Login; green CI; reproducible backend.

### Sprint 1 — Authentication (M1)

- **Goal:** working identity + role routing.
- **Features:** register, login, forgot password, session restore, logout.
- **Technical tasks:** auth domain/data/presentation; `currentProfileProvider`; router redirect + guards; Keychain storage; verify `handle_new_user`.
- **Testing tasks:** use-case units; repository failure mapping; login/register widget states; session-restore test.
- **Review tasks:** confirm role read from `profiles` not client; refresh single-flight.
- **Deliverables:** both roles authenticate and land correctly; session persists.

### Sprint 2 — Home + Location (M2)

- **Goal:** status + live geofence feedback.
- **Features:** Home (clock, status, summary), GPS distance, mini-map.
- **Technical tasks:** `LocationService`; `schoolProvider`; `todayAttendanceProvider` (cache-first); permission flow; offline banner.
- **Testing tasks:** Haversine units; permission-denied widget; cache-then-refresh test.
- **Review tasks:** verify SDK use only in `services/`; rebuild minimization on Home.
- **Deliverables:** Home shows today status and distance; degrades offline.

### Sprint 3 — Check-In + Face (M3)

- **Goal:** the core value path.
- **Features:** face verification, check-in orchestration, success UX.
- **Technical tasks:** `FaceService` (ML Kit + liveness); `StorageService` upload; `rpc_submit_check_in`; repository/datasource; `checkInController`; screens; invalidate today.
- **Testing tasks:** boundary status units; geofence edges; duplicate mapping; upload-failure path; integration happy path.
- **Review tasks:** confirm no client-trusted status; atomic RPC; evidence private.
- **Deliverables:** teacher checks in; server derives truth; duplicates blocked.

### Sprint 4 — Check-Out (M4)

- **Goal:** complete the daily cycle.
- **Features:** check-out with 16:00 gate + duration.
- **Technical tasks:** `rpc_submit_check_out`; update datasource; providers/screens; verify duration trigger.
- **Testing tasks:** 15:59/16:00 gate; no-checkin guard; duration correctness.
- **Review tasks:** timezone correctness at the gate.
- **Deliverables:** full check-in→check-out cycle works end to end.

### Sprint 5 — History / Detail / Profile (M5a)

- **Goal:** teacher self-service.
- **Features:** ranged history, detail, profile view/edit/password/avatar.
- **Technical tasks:** paginated history datasource; `historyProvider.family`; detail with signed URLs; profile slices.
- **Testing tasks:** pagination; range filter; update rollback; avatar prefix restriction.
- **Review tasks:** signed-URL access checks; cache correctness.
- **Deliverables:** history/detail/profile complete.

### Sprint 6 — Notifications + Scheduler (M5b + M6)

- **Goal:** feed + server-driven rules.
- **Features:** realtime notifications, badge; reminders + auto check-out.
- **Technical tasks:** realtime `notificationsProvider`; local notifications; `attendance-scheduler` + `broadcast-announcement`; pg_cron; dedupe.
- **Testing tasks:** unread count; mark-read rollback; scheduler idempotency (simulated ticks); auto-checkout on open rows.
- **Review tasks:** idempotency keys; timezone handling in function.
- **Deliverables:** notifications live; scheduler operating reliably.

### Sprint 7 — Admin (M7)

- **Goal:** oversight.
- **Features:** dashboard, today (realtime), teacher list/detail, recap, statistics.
- **Technical tasks:** `AdminRepository` scoped queries; providers; screens; views/mviews; charts.
- **Testing tasks:** RLS same-school; aggregate correctness; realtime today; pagination.
- **Review tasks:** confirm no client privilege; query cost.
- **Deliverables:** admin oversight complete and RLS-safe.

### Sprint 8 — Hardening + Release (M8 + P7)

- **Goal:** production readiness and ship.
- **Features:** offline polish, a11y, perf, error UX.
- **Technical tasks:** finalize Hive caching; a11y labels; perf tuning; regression suite; release build config; deploy backend to staging→prod.
- **Testing tasks:** full regression; performance; edge cases; manual QA matrix.
- **Review tasks:** all §14 gates; release checklist (TDD §20.10).
- **Deliverables:** RC → Production; monitoring live.

```mermaid
graph LR
    S0[S0 Foundation] --> S1[S1 Auth] --> S2[S2 Home+GPS] --> S3[S3 Check-In]
    S3 --> S4[S4 Check-Out] --> S5[S5 History/Profile]
    S5 --> S6[S6 Notif+Scheduler] --> S7[S7 Admin] --> S8[S8 Hardening+Release]
    style S3 fill:#fff7e6,stroke:#e0a44a
```

---

## 7. Technical Tasks

Concrete task lists by area. These are the atomic units an agent executes; each maps to a milestone.

### 7.1 Flutter (app shell & features)
- Scaffold `lib/` per TDD §3; implement `bootstrap.dart` (Hive init, Supabase init, guarded zone), `app.dart` (`ProviderScope` + `MaterialApp.router`).
- Implement `core/theme` (colors/typography/spacing), `core/error` (sealed `Failure` + mapper), `core/routing` (GoRouter + guards), `core/constants` (`TimeWindows`, enums).
- Build feature slices in order (auth → home → attendance → history → notifications → profile → admin → settings), each domain→data→presentation.
- Implement shared widgets (`PrimaryButton`, `StatusChip`, `GpsIndicator`, `RealtimeClock`, `EmptyState`, `ErrorRetry`, `MiniMap`, `StatCard`, `ChartPanel`).

### 7.2 Supabase (platform)
- Initialize project(s) for dev/staging/prod.
- Wire `SupabaseService` wrapper; expose narrow methods to datasources.
- Configure Auth (email/password, verification, password policy).
- Deploy Edge Functions; set function env (service-role key).

### 7.3 Database
- Author migrations `0001–0015` (tables, indexes, triggers, RLS, RPCs, views, buckets, cron) in order.
- Implement triggers: `set_updated_at`, `derive_attendance_status`, `compute_working_duration`, `handle_new_user`.
- Implement RPCs: `rpc_submit_check_in`, `rpc_submit_check_out`.
- Add indexes per TDD §16.8; enforce `UNIQUE(teacher_id, attendance_date)`.

### 7.4 Authentication
- Implement sign-up/in/out, forgot password, session restore.
- Mirror refresh token to Keychain; single-flight refresh; clear on failure.
- Role resolution from `profiles`; router redirect by role.

### 7.5 Storage
- Create `attendance-photos` and `avatars` (private) + storage policies (own-prefix writes; admin/owner reads).
- Implement `StorageService.uploadAttendancePhoto` and `signedUrl`.
- Compress images (~640px, ~70% JPEG) before upload.

### 7.6 Notifications
- Realtime subscription filtered by `user_id`.
- Local notifications with `route` payload; channel setup on init.
- Scheduler writes `checkout_reminder`, `auto_checkout`, `system_announcement`.

### 7.7 GPS (Geolocator)
- Contextual permission request at first check-in; rationale + Settings link on denial.
- Best-of-stream position sampling; Haversine distance; capture mock-location flag.

### 7.8 Google Maps
- Mini-map showing school circle (radius) + user pin; live updates from location stream.
- Restrict Maps key by bundle id; key via `--dart-define`.

### 7.9 Face Detection (ML Kit)
- `FaceDetectorOptions` (accurate, classification, tracking, minFaceSize 0.15).
- Single-face + quality gates (yaw/pitch ≤ 15°); liveness (blink/smile across ≥2 frames).
- Capture still, compress, return bytes; always `close()` detector and dispose camera.

### 7.10 Offline Cache (Hive)
- Register adapters for cache DTOs (not entities).
- Boxes: `today_box`, `history_box`, `profile_box`, `settings_box` (+ `pending_box` phase 2, feature-flagged off).
- Write-through on read; staleness banners offline.

### 7.11 Security
- Enable RLS on every table in the same migration; deny-by-default policies.
- Secrets only via `--dart-define`; service-role key only in Edge Function env.
- Optional Hive encryption if cached PII sensitivity rises.

### 7.12 Logging
- `AppLogger` (leveled) + `ProviderObserver` (debug).
- Structured records `{level, feature, action, code, latencyMs}`; no PII.

### 7.13 Testing
- Unit (use cases, engine boundaries, mappers, utils), widget (four states, rule-driven UI), integration (check-in/out happy path), RLS integration (two users).
- Coverage gate ≥ 70%; engine ~100%.

### 7.14 CI/CD
- GitHub Actions: format → analyze → test → coverage gate → (on main) build iOS → TestFlight.
- Supabase CLI deploy of migrations + functions to staging then prod.
- Conventional Commits; semver + build number; tag triggers release.

```mermaid
flowchart TD
    subgraph Client tasks
        FL[Flutter shell] --> FEAT[Feature slices]
        FEAT --> UIW[Shared widgets]
    end
    subgraph Server tasks
        DB[Migrations+RLS] --> RPC[RPCs+Triggers]
        RPC --> EF[Edge Functions+Cron]
    end
    subgraph Cross-cutting
        SEC[Security] --- LOG[Logging] --- TST[Testing] --- CI[CI/CD]
    end
    DB --> FEAT
    EF --> FEAT
```

---

## 8. Feature Dependency Graph

Dependencies flow from identity to data-producing features to data-consuming features. Server rules (scheduler) sit between production (check-in/out) and consumption (admin/notifications) because they operate on produced records.

```mermaid
graph TD
    FOUND[Foundation: schema/RLS/skeleton] --> AUTH[Authentication]
    AUTH --> PROFILE[Profile]
    AUTH --> HOME[Home + Location]
    HOME --> CHECKIN[Check-In]
    CHECKIN --> CHECKOUT[Check-Out]
    CHECKOUT --> HISTORY[History + Detail]
    CHECKOUT --> SCHED[Scheduler: reminders/auto-checkout]
    SCHED --> NOTIF[Notifications feed]
    CHECKIN --> NOTIF
    HISTORY --> ADMIN[Admin Dashboard]
    NOTIF --> ADMIN
    ADMIN --> STATS[Statistics/Recap]
    style CHECKIN fill:#fff7e6,stroke:#e0a44a
```

### 8.1 Why each dependency exists

- **Foundation → everything:** all features assume the schema, RLS, buckets, DI, routing, and theme exist. Building a feature before the foundation means inventing schema ad hoc — forbidden.
- **Auth → Profile / Home / all:** features need `currentProfileProvider` (id, role, school_id). Without identity there is no row ownership and no RLS scoping.
- **Home + Location → Check-In:** check-in needs a live position and the school geofence, both surfaced by Home/Location, before it can gather evidence.
- **Check-In → Check-Out:** check-out updates the same daily row; it cannot exist without a check-in row and the attendance schema/RPCs in place.
- **Check-Out → History:** history browses completed/partial records; it needs real attendance data to display.
- **Check-Out → Scheduler:** the scheduler acts on **open** records (reminders) and closes them (auto check-out at 04:00), so it needs the check-in/out lifecycle to exist first.
- **Scheduler + Check-In → Notifications:** notification rows are produced by check-in (success/late/outside_radius) and by the scheduler (reminder/auto_checkout); the feed consumes them.
- **History + Notifications → Admin:** admin aggregates and displays produced data across teachers; it is a pure consumer and therefore last among features.
- **Admin → Statistics/Recap:** stats are derived views over the same admin-scoped data; they build on the admin data layer.

---

## 9. Development Order

The exact coding order, optimized so that every step compiles and every dependency is satisfied before its consumer.

1. **Project setup** — repo, `pubspec.yaml`, CI skeleton, `--dart-define` config.
2. **Folder structure** — full `lib/` scaffold per TDD §3.
3. **Dependency injection & bootstrap** — `bootstrap.dart`, `app.dart`, `envProvider`, `supabaseServiceProvider`.
4. **Theme** — colors/typography/spacing tokens.
5. **Routing** — GoRouter, route constants, guards (with a temporary auth stub).
6. **Backend foundation** — migrations `0001–0015`, RLS, buckets, seed; RLS tests.
7. **Authentication** — domain→data→presentation; wire real guards; secure storage.
8. **Profile** — depends on auth; simple slice that also exercises storage (avatar) early.
9. **Home + Location** — status + geofence feedback; services in `services/`.
10. **Check-In** — face + upload + RPC + derivation; the core.
11. **Check-Out** — 16:00 gate + duration.
12. **History + Detail** — consume attendance data.
13. **Notifications** — realtime feed + local notifications.
14. **Scheduler** — Edge Function + cron (server rules on real records).
15. **Dashboard (Admin)** — oversight over produced data.
16. **Statistics/Recap** — views/charts over admin data.
17. **Settings** — preferences (low risk, any time after skeleton).
18. **Testing hardening** — fill coverage, integration, regression.
19. **Release** — staging deploy, RC, production.

### 9.1 Why this order is optimal

The order strictly respects the dependency graph (§8) while front-loading the riskiest integration (check-in) as early as identity and location allow. Foundation precedes features so nothing invents schema. Auth precedes everything user-scoped so RLS and ownership work from the first feature. Profile is slotted right after auth because it is small and forces the storage path (avatars) to be proven before the higher-stakes attendance-photo path. Home/Location precede check-in because check-in consumes live location and the geofence. Check-out follows check-in because it updates the same row. Data-consuming features (history, notifications, admin, stats) come after the data-producing ones. The scheduler is placed right after check-out/notifications so it operates on a real lifecycle. Settings and testing hardening are order-independent and therefore scheduled to fill gaps without blocking the critical path. This sequence guarantees a compiling, demonstrable app after every step.

---

## 10. Database Roadmap

Tables are implemented in the migration order defined by the TDD (`0001–0015`), which respects foreign-key dependencies and lets each migration re-run safely.

### 10.1 Table Implementation Order & Rationale

| Order | Migration | Table / object | Why here |
|---|---|---|---|
| 1 | 0001 | `schools` (+ `set_updated_at`) | referenced by profiles/attendance/holidays; no dependencies |
| 2 | 0002 | `profiles` (FK→auth.users, →schools) | identity; needed by every user-scoped table |
| 3 | 0003 | `attendance` (+ unique index) | core; depends on profiles + schools |
| 4 | 0004 | `notifications` | depends on profiles (+ optional attendance FK) |
| 5 | 0005 | `holidays` | depends on schools; used by check-in eligibility |
| 6 | 0006 | `leave_requests` | future-ready; depends on profiles |
| 7 | 0007 | triggers (derive/duration) | require attendance to exist |
| 8 | 0008 | `handle_new_user` | requires profiles + auth |
| 9 | 0009 | enable RLS | after all tables exist |
| 10 | 0010 | RLS policies | after RLS enabled |
| 11 | 0011 | RPCs (checkin/checkout) | require tables + triggers |
| 12 | 0012 | `v_attendance_admin` | admin reads; requires attendance+profiles |
| 13 | 0013 | `mv_monthly_stats` | scale path; requires attendance |
| 14 | 0014 | storage buckets + policies | evidence/avatars |
| 15 | 0015 | pg_cron schedule | requires scheduler function deployed |

### 10.2 Migration Principles

Migrations are numbered and **forward-only**. Every policy migration uses `drop policy if exists` before `create policy` to remain idempotent during development (this directly prevents the `policy already exists` error). Destructive changes ship as expand→migrate→contract across releases so a rolling app population never meets a schema it cannot read. Staging receives migrations before production; the app build requiring a migration is never promoted ahead of it.

```mermaid
graph LR
    S[schools] --> P[profiles]
    P --> A[attendance]
    P --> N[notifications]
    S --> H[holidays]
    P --> L[leave_requests]
    A --> TR[triggers]
    A --> RPC[RPCs]
    A --> V[views/mviews]
    style A fill:#fff7e6,stroke:#e0a44a
```

### 10.3 When Data Seeding Happens

A seed school and one admin profile are created in M0 so authentication and RLS have something to resolve against. Holidays are seeded per deployment. No teacher rows are seeded in prod (they self-register); dev/staging seed representative fixtures for testing.

---

## 11. Supabase Roadmap

Supabase capabilities are enabled in the order features need them.

| Order | Capability | Milestone | Notes |
|---|---|---|---|
| 1 | Auth (email/password) | M0/M1 | verification + password policy; `handle_new_user` trigger |
| 2 | RLS + policies | M0 | deny-by-default on every table; two-user tests |
| 3 | Database functions/triggers | M0/M3/M4 | status derivation, duration, updated_at |
| 4 | RPC | M3/M4 | `rpc_submit_check_in`, `rpc_submit_check_out` |
| 5 | Storage buckets + policies | M0/M3 | `attendance-photos`, `avatars` (private) |
| 6 | Indexes | M0 | hot-path indexes per TDD §16.8 |
| 7 | Realtime | M5 | filtered subscriptions (user_id / school_id) |
| 8 | Edge Functions | M6 | scheduler, broadcast, (optional) validate/sign-url |
| 9 | Cron (pg_cron) | M6 | every 15 min → scheduler |
| 10 | Views / materialized views | M7 | admin recap + monthly stats at scale |

### 11.1 Sequencing Rationale

Auth and RLS come first because nothing is secure or user-scoped without them. Triggers/RPCs are needed for the core check-in/out to be server-authoritative. Storage is needed for evidence at check-in. Realtime is introduced when the notifications feed and admin today view need live updates. Edge Functions + cron arrive at M6 because they act on the attendance lifecycle produced by M3/M4. Views/materialized views are last, serving admin aggregation at M7.

```mermaid
flowchart LR
    AUTH[Auth] --> RLS[RLS]
    RLS --> TRG[Triggers/Functions]
    TRG --> RPCX[RPCs]
    RPCX --> STOR[Storage]
    STOR --> RT[Realtime]
    RT --> EF[Edge Functions]
    EF --> CRON[Cron]
    CRON --> VIEWS[Views/MViews]
```

---

## 12. UI Roadmap

Screens are implemented in dependency order; shared state widgets (loading/empty/error) are built early because every screen reuses them.

| Order | Screen(s) | Milestone | Depends on |
|---|---|---|---|
| 1 | Loading/Empty/Error components | M0 | theme |
| 2 | Splash | M0/M1 | router, session restore |
| 3 | Login / Register / Forgot | M1 | auth providers |
| 4 | Home | M2 | today status, location |
| 5 | Check-In / Face | M3 | location, face, storage |
| 6 | Check-Out | M4 | check-in lifecycle |
| 7 | History / Attendance Detail | M5 | attendance data |
| 8 | Notifications | M5 | realtime feed |
| 9 | Profile / Edit / Password / Settings | M5 | profile providers |
| 10 | Admin: Dashboard/Today/List/Detail/Recap/Statistics | M7 | admin data |

### 12.1 State-First UI Rule

Every screen ships with all four states from the start: **loading** (spinner/skeleton), **empty** (friendly guidance), **success** (data), **error** (typed `Failure` message + recovery action). The reusable `EmptyState`, `ErrorRetry`, and a centered spinner are built in M0 so no screen reinvents them. Rule-driven UI (check-out disabled before 16:00; GPS banners; duplicate messaging) is specified per the PRD and wired as each feature lands.

```mermaid
stateDiagram-v2
    [*] --> Loading
    Loading --> Success: data
    Loading --> Empty: no data
    Loading --> Error: Failure
    Error --> Loading: retry
    Empty --> Loading: refresh
```

---

## 13. Testing Roadmap

Testing is continuous, not a phase. Each milestone adds the test types relevant to what it introduced; M8 closes gaps and runs full regression.

### 13.1 Stages

- **Unit tests (from M0):** use cases, attendance-engine boundaries (05:59/06:00, 07:15/07:16, 15:59/16:00), geofence edges (≤1000m allowed; >1000m rejected), mappers, utils. Engine ~100%.
- **Widget tests (from M1):** four states per screen; rule-driven UI (disabled check-out, duplicate message, GPS banners).
- **Integration tests (from M3):** check-in and check-out happy paths against a test Supabase project; assert server-derived status and duration.
- **RLS integration (from M0):** two seeded users assert teacher isolation and admin same-school read.
- **Manual testing (each milestone):** device testing of permissions, camera, GPS in real conditions.
- **Edge-case testing (M3+):** permission denial, upload failure, offline mid-flow, spoofed GPS, holiday, duplicate.
- **Performance testing (M2+, formalized M8):** cold start ≤ 3s, check-in ≤ 20s median, list loads, frame budgets.
- **Regression testing (M4+):** prior acceptance criteria re-run on every PR via CI.

### 13.2 Coverage Targets

| Area | Target |
|---|---|
| Domain use cases | ~100% |
| Attendance engine helpers | ~100% |
| Repositories | high (failure mapping + cache) |
| Overall | ≥ 70% (CI gate) |

```mermaid
graph TD
    U[Unit] --> W[Widget]
    W --> I[Integration]
    I --> RLS[RLS integration]
    RLS --> M[Manual + Edge cases]
    M --> P[Performance]
    P --> R[Regression each PR]
```

---

## 14. Quality Gates

Every milestone/PR must pass all gates before merge. These are non-negotiable and enforced in CI plus review.

| Gate | Requirement | Enforced by |
|---|---|---|
| Code Review | ≥1 approval; §18 checklist satisfied | human/agent reviewer |
| Lint | `flutter_lints` + curated rules clean | CI `flutter analyze` |
| Formatting | `dart format` no diff | CI |
| Analyzer | zero analyzer errors/warnings | CI |
| Tests | all pass; new code covered | CI `flutter test` |
| Coverage | ≥ 70% overall; engine ~100% | CI coverage gate |
| Performance | budgets met (TDD §16.7) | perf checks / manual |
| Security Review | RLS enabled+tested for new tables; no secrets; server authority intact | reviewer |
| Manual QA | milestone acceptance criteria verified on device | QA |

```mermaid
flowchart LR
    PR[PR opened] --> FMT[format]
    FMT --> AN[analyze]
    AN --> TST[tests]
    TST --> COV[coverage >=70%]
    COV --> SEC[security review]
    SEC --> QA[manual QA]
    QA --> REV[code review]
    REV --> MERGE[merge]
    style MERGE fill:#eefaf0,stroke:#3aa76d
```

A PR that fails any gate does not merge. A change that breaks a prior milestone's acceptance criteria is treated as a failing gate (regression) regardless of the new feature's quality.

---

## 15. Release Plan

Five stages progress from internal validation to public release. Each stage states goals, required features, blocking issues, and exit criteria.

### 15.1 Alpha (internal, feature-incomplete)

- **Goals:** validate the core loop (auth → check-in → check-out) on real devices.
- **Required features:** M0–M4 complete.
- **Blocking issues:** any check-in/out integrity defect; RLS leak; crash on core path.
- **Exit criteria:** core loop stable on test devices; RLS tests green; no P0 defects on the critical path.

### 15.2 Internal Testing

- **Goals:** exercise supporting features and the scheduler with a small internal group.
- **Required features:** M5 + M6 complete.
- **Blocking issues:** scheduler duplicates/misses; realtime feed failures; signed-URL access errors.
- **Exit criteria:** reminders + auto check-out reliable across a full day cycle; notifications live; profile/history stable.

### 15.3 Beta (limited external)

- **Goals:** real teachers + at least one admin in a pilot school.
- **Required features:** M7 complete (admin oversight).
- **Blocking issues:** cross-school data exposure; incorrect stats; permission friction blocking attendance.
- **Exit criteria:** a pilot school runs a full week; admin figures reconcile with records; no data-isolation issues.

### 15.4 Release Candidate

- **Goals:** production-representative build; hardening complete.
- **Required features:** M8 complete.
- **Blocking issues:** any failing quality gate; perf budget miss; open P0/P1.
- **Exit criteria:** all §14 gates green; perf budgets met; migrations/functions verified on staging; release checklist (TDD §20.10) satisfied.

### 15.5 Production

- **Goals:** public App Store release.
- **Required features:** RC promoted.
- **Blocking issues:** store rejection; unverified prod backend; missing monitoring.
- **Exit criteria:** store approval; prod migrations + Edge Functions deployed; monitoring/alerts live; tagged release + changelog.

```mermaid
flowchart LR
    A[Alpha<br/>M0-M4] --> I[Internal<br/>M5-M6]
    I --> B[Beta<br/>M7]
    B --> RC[Release Candidate<br/>M8]
    RC --> P[Production]
    style P fill:#eefaf0,stroke:#3aa76d
```

### 15.6 Release Readiness Checklist

- [ ] All milestone acceptance criteria pass.
- [ ] Quality gates green on the release commit.
- [ ] Migrations applied + verified on staging; RLS tests pass.
- [ ] Edge Functions deployed; scheduler observed over a full cycle.
- [ ] Performance budgets met on target devices.
- [ ] Secrets present in prod env; none in the repo; service-role key server-only.
- [ ] Version bumped (semver) + tagged; changelog generated.
- [ ] Monitoring/alerts configured (scheduler health, RLS denials, crash reports).

---

## 16. Risk Register

Risks carry likelihood (L/M/H), impact (L/M/H), the milestone where they first matter, and mitigation. These align with the TDD's risk section and the PRD's constraints.

| ID | Risk | L | I | First at | Mitigation |
|---|---|---|---|---|---|
| R1 | GPS accuracy / drift (urban/indoor) | M | M | M2/M3 | best-of-stream sampling; generous default radius (1000m); live distance UI; reject out-of-range with `OUT_OF_RANGE` (no row) so teachers aren't blocked |
| R2 | Face detection failure / friction | M | M | M3 | tunable thresholds; clear guidance; retry; `accurate` mode; abort only if hardware unavailable |
| R3 | Location spoofing (mock GPS) | M | H | M3 | read mock flag; server re-derivation of validity; anomaly logging; liveness raises spoof cost; device-integrity (roadmap) |
| R4 | Poor / no network | H | M | M2+ | cache-first reads + banners; online-authoritative writes with atomic RPC; safe retry |
| R5 | Offline write conflicts (phase 2) | M | M | M8+ | idempotency keys + daily unique index; reconcile-to-existing on duplicate; feature-flagged off in MVP |
| R6 | Notification reliability (iOS) | M | M | M6 | in-app feed as source of truth; local notifications foreground; APNs phase 2 |
| R7 | Scheduler missed/duplicate runs | L | M | M6 | 15-min cadence + catch-up; idempotent dedupe; alert on consecutive misses |
| R8 | Supabase downtime / limits | L | M | all | filtered realtime; pagination; backoff; cached reads; graceful degradation |
| R9 | Permission denial (location/camera) | M | M | M2/M3 | contextual request + rationale + Settings deep link; non-attendance features still work |
| R10 | Battery drain (GPS/camera) | M | M | M3 | acquire location only during check-in; dispose camera/detector promptly; no background watcher in MVP |
| R11 | Storage upload failure | M | M | M3 | retry with backoff; abort if unrecoverable (evidence required); no partial row |
| R12 | RLS misconfiguration → data leak | L | H | M0 | deny-by-default; two-user RLS tests in CI; security review gate; RLS in same PR as table |
| R13 | Timezone errors at rule boundaries | L | H | M3/M4/M6 | evaluate all windows in school tz on server; boundary unit tests |
| R14 | Migration idempotency (`policy already exists`) | M | L | M0 | `drop policy if exists` before create; forward-only numbering |
| R15 | Scope creep into future features | M | M | any | strict MVP boundary (§17); future items gated behind seams |

```mermaid
quadrantChart
    title Risk exposure (likelihood x impact)
    x-axis Low Likelihood --> High Likelihood
    y-axis Low Impact --> High Impact
    quadrant-1 Monitor closely
    quadrant-2 Mitigate now
    quadrant-3 Accept/watch
    quadrant-4 Contingency
    "R3 Spoofing": [0.55, 0.85]
    "R4 Network": [0.8, 0.55]
    "R12 RLS leak": [0.3, 0.9]
    "R13 Timezone": [0.3, 0.85]
    "R1 GPS": [0.55, 0.5]
    "R2 Face": [0.55, 0.5]
    "R6 Notif": [0.5, 0.5]
    "R7 Scheduler": [0.3, 0.5]
    "R10 Battery": [0.5, 0.45]
```

### 16.1 Residual Risk Acceptance

The MVP knowingly accepts (per TDD §22.2): no true offline attendance capture (mitigated by client-side gating + connectivity requirement), liveness that resists photos but not sophisticated video replay (mitigated by roadmap recognition), and reliance on Supabase availability (mitigated by cache-first reads). None compromises data integrity; each has a roadmap path.

---

## 17. Future Roadmap

These are explicitly **out of MVP scope** and must not be built during M0–M8. Each is anticipated at an architectural seam (TDD §23) so it can be added without major refactoring.

| Feature | Post-MVP phase | Enabling seam |
|---|---|---|
| QR attendance | Fast-follow | check-in composes independent validators; add QR factor |
| Shift management | Fast-follow | `shifts` table; derivation reads shift windows vs. school defaults |
| Leave request | Fast-follow | `leave_requests` already modeled; add approval RPC + admin UI |
| Attendance analytics/reports | Fast-follow | materialized views + export |
| Multiple schools per teacher | Growth | `teacher_schools` join; RLS by membership |
| Web dashboard | Growth | framework-free domain reused by Flutter Web/admin client |
| Desktop support | Growth | same domain/data layers |
| Push notifications (APNs) | Growth | `device_tokens` table; scheduler calls APNs |
| Biometric / AI face recognition | Later | swap `FaceService` + enrollment `face_templates` |
| Payroll integration | Later | consume attendance exports/views |
| Dark mode | Anytime | theme tokens already centralized |
| Localization (i18n) | Anytime | `intl` in place; externalize strings |

```mermaid
timeline
    title Post-MVP Evolution
    Fast-follow : QR attendance : Shift management : Leave approval : Analytics/reports
    Growth : Multi-school : Web dashboard : Desktop : Push (APNs)
    Later : Face recognition : Payroll : Advanced AI
    Anytime : Dark mode : Localization
```

### 17.1 MVP Boundary Rule

If a task is not required by M0–M8 acceptance criteria, it is future scope. Agents must not implement future items opportunistically, even when "it's easy now" — doing so risks the MVP timeline and may violate the architecture's staged evolution. Future work is captured here and revisited after production release.

---

## 18. AI Agent Execution Plan

This section is written specifically for AI coding agents. Follow it literally.

### 18.1 Implementation Sequence

Execute milestones **in order**: M0 → M1 → M2 → M3 → M4 → M5 → M6 → M7 → M8. Within a milestone, build each feature as domain → data → presentation → tests. Do not start a milestone until the previous one's Definition of Done is met and its acceptance criteria pass.

```mermaid
flowchart LR
    M0--> M1 --> M2 --> M3 --> M4 --> M5 --> M6 --> M7 --> M8
    style M3 fill:#fff7e6,stroke:#e0a44a
```

### 18.2 Files to Create (per milestone, indicative)

- **M0:** `pubspec.yaml`, `analysis_options.yaml`, `lib/bootstrap.dart`, `lib/app/app.dart`, `lib/core/**` (config, error, network, routing, theme, utils, constants), `lib/services/*_service.dart` (interfaces + impls), `supabase/migrations/0001–0015`, `supabase/functions/**` (stubs), `test/helpers/**`, RLS tests.
- **M1:** `features/auth/**` (entities, `auth_repository.dart`, use cases, datasource, impl, providers, screens), router guards wired.
- **M2:** `features/home/**`, `services/location_service.dart` impl, Maps widget, `todayAttendanceProvider`.
- **M3:** `features/attendance/**` (check-in path), `services/face_service.dart`, `services/storage_service.dart`, `rpc_submit_check_in` migration, check-in tests.
- **M4:** check-out path + `rpc_submit_check_out`; duration verified.
- **M5:** `features/{history,notifications,profile}/**`.
- **M6:** `supabase/functions/attendance-scheduler`, `broadcast-announcement`; `0015_cron.sql`.
- **M7:** `features/admin/**`, views/mviews.
- **M8:** caching finalization, a11y, perf, regression tests, release config.

### 18.3 Files / Areas NOT to Modify Casually

- **Migrations already applied:** never edit a shipped migration; add a new forward migration instead.
- **Domain interfaces once consumed:** change behind the interface, not the signature, unless coordinating all callers.
- **Server derivation (triggers/RPCs):** do not move this logic to the client; do not weaken RLS.
- **`services/` seam:** do not import SDKs outside it; do not leak SDK types upward.
- **Business-rule constants:** change `TimeWindows`/school defaults deliberately; they mirror the DB.

### 18.4 Architecture Rules (hard constraints)

1. Dependency Rule: domain imports nothing outward.
2. SDKs only in `services/`.
3. Presentation reaches data only via providers; no cross-feature imports except domain/shared.
4. Every use case returns `Either<Failure, T>`; no untyped throws to UI.
5. Every screen implements loading/empty/success/error.
6. Server decides time/geofence/role/status; client mirrors for UX only.
7. Every new table ships with RLS enabled + a policy test in the same PR.
8. Secrets via `--dart-define`; service-role key never on client.
9. No substitute libraries (Riverpod/GoRouter/Hive/Supabase as specified).
10. Enums as text+CHECK; UUID PKs; `timestamptz` UTC; evaluate windows in school tz.

### 18.5 Coding Rules

Use immutable entities + `copyWith`; one public class per file; `snake_case` files, `PascalCase` classes; providers end `Provider`, controllers `Controller`, use cases are verbs; DTOs map to/from entities explicitly (client never sends authoritative `status`/`processing_status`); `const` widgets and `select` for rebuild minimization; ordered imports; trailing commas; no `print` (use logger); no swallowed exceptions.

### 18.6 Review Checklist (run before marking any task done)

- [ ] Dependency Rule respected (no outward domain imports).
- [ ] Time/geofence/role/status validated server-side.
- [ ] New tables: RLS enabled + policy test present.
- [ ] Use cases return typed `Failure`; UI maps to actions.
- [ ] Loading/empty/success/error all implemented.
- [ ] SDKs only in `services/`; no cross-feature imports.
- [ ] Secrets via `--dart-define`; no service-role key on client.
- [ ] `UNIQUE(teacher_id, attendance_date)` intact; duplicate handled.
- [ ] Boundary times + geofence edges tested.
- [ ] `dart format`, `flutter analyze`, tests, coverage all green.

### 18.7 Refactoring Rules

Refactor within a layer freely; never leak a lower layer upward. When extracting, move logic **down** toward domain/services. Keep public repository/use-case APIs stable; change implementations behind interfaces. No speculative abstraction beyond the documented roadmap seams. If a refactor touches a shipped migration, write a new migration instead of editing the old one.

### 18.8 Testing Before Completion

A task is not complete until: relevant unit tests exist and pass (engine boundaries where applicable), the screen's four states are covered, any new table has an RLS test, integration tests still pass, and coverage stays ≥ 70% (engine ~100%). Run the full quality-gate sequence (§14) locally before opening a PR.

### 18.9 Definition of Done (task-level)

A task is Done when: (1) its milestone acceptance criteria (the relevant subset) pass; (2) all four UI states exist where UI is involved; (3) server-side rules are enforced where specified; (4) typed failures are handled with recovery actions; (5) tests pass and coverage holds; (6) `flutter analyze` is clean; (7) it degrades gracefully offline; (8) docs/comments reference the relevant rule ids.

### 18.10 Stopping Conditions (halt and ask)

Stop and request human input when:
- A requirement in the PRD/TDD is ambiguous or appears to conflict with another requirement.
- A task would require changing a shipped migration, weakening RLS, or moving a business rule to the client.
- A dependency for the current milestone is missing or its acceptance criteria are not met.
- A third-party/permission constraint (camera, location, APNs) blocks an acceptance criterion.
- Coverage or a quality gate cannot be satisfied without violating an architecture rule.
- Implementing the request would introduce a future-scope feature (§17) into the MVP.

```mermaid
flowchart TD
    T[Start task] --> C{Deps met + criteria clear?}
    C -- no --> STOP[Halt: ask human]
    C -- yes --> B[Build domain->data->presentation]
    B --> TST[Write+run tests]
    TST --> G{All gates green?}
    G -- no --> FIX[Fix within architecture rules]
    FIX --> TST
    G -- yes --> DONE[Mark Done + open PR]
    style STOP fill:#fdeef2,stroke:#d95a86
    style DONE fill:#eefaf0,stroke:#3aa76d
```

---

## Appendix A — Master Milestone Checklist

A single, tickable list an agent or lead can drive execution from. Each milestone is Done only when every box is checked and its acceptance criteria pass.

### M0 — Foundation
- [ ] Repo, `pubspec.yaml`, `analysis_options.yaml`, CI skeleton created
- [ ] Full `lib/` scaffold per TDD §3
- [ ] `bootstrap.dart` + `app.dart` (ProviderScope + MaterialApp.router)
- [ ] `core/` config/error/network/routing/theme/utils/constants
- [ ] `services/` interfaces defined
- [ ] Migrations `0001–0015` authored and applied
- [ ] RLS enabled on all tables + policies
- [ ] Storage buckets + policies (private)
- [ ] Seed school + admin
- [ ] RLS two-user tests pass; analyzer clean; app boots to Splash→Login

### M1 — Authentication
- [ ] Auth domain/data/presentation slices
- [ ] `currentProfileProvider`; router guards + role redirect
- [ ] Keychain token storage; single-flight refresh
- [ ] `handle_new_user` verified
- [ ] Both roles log in and route correctly; session restores; logout clears storage

### M2 — Home + Location
- [ ] `LocationService` + Google Maps mini-map
- [ ] `todayAttendanceProvider` (cache-first)
- [ ] Permission flow + Settings deep link
- [ ] Live distance vs. geofence; offline banner
- [ ] Home renders four states

### M3 — Check-In + Face
- [ ] `FaceService` (ML Kit + liveness); camera dispose/detector close
- [ ] `StorageService` upload (compressed, private)
- [ ] `rpc_submit_check_in`; server derivation verified
- [ ] Duplicate blocked by unique index; out-of-range → `OUT_OF_RANGE`
- [ ] Boundary + geofence-edge tests pass; four UI states

### M4 — Check-Out
- [ ] `rpc_submit_check_out`; 16:00 gate (client + server)
- [ ] Duration trigger verified; status → `checked_out`
- [ ] No-checkin guard; 15:59/16:00 tests pass

### M5 — History / Notifications / Profile
- [ ] History + detail (paginated, cached, signed URLs)
- [ ] Realtime notifications feed + badge; local notifications
- [ ] Profile view/edit/password/avatar (own-prefix)
- [ ] All four states per screen

### M6 — Scheduler
- [ ] `attendance-scheduler` + `broadcast-announcement` deployed
- [ ] pg_cron every 15 min
- [ ] Reminders 20:00→04:00 (deduped); auto check-out at 04:00
- [ ] Idempotent + catch-up verified

### M7 — Admin
- [ ] Dashboard/today/list/detail/recap/statistics
- [ ] Views/mviews; charts
- [ ] RLS same-school enforced; stats reconcile; realtime today

### M8 — Hardening + Release
- [ ] Offline cache finalized; a11y labels/contrast
- [ ] Perf budgets met (cold ≤3s; check-in ≤20s median)
- [ ] Coverage ≥70% (engine ~100%); regression suite green
- [ ] Release checklist (§15.6) satisfied

---

## Appendix B — Progress Tracking Tables

### B.1 Milestone Progress

| Milestone | Status | Owner | Start | End | Blockers |
|---|---|---|---|---|---|
| M0 Foundation | ☐ Not started / ☐ In progress / ☐ Done | | | | |
| M1 Authentication | ☐ / ☐ / ☐ | | | | |
| M2 Home + Location | ☐ / ☐ / ☐ | | | | |
| M3 Check-In + Face | ☐ / ☐ / ☐ | | | | |
| M4 Check-Out | ☐ / ☐ / ☐ | | | | |
| M5 History/Notif/Profile | ☐ / ☐ / ☐ | | | | |
| M6 Scheduler | ☐ / ☐ / ☐ | | | | |
| M7 Admin | ☐ / ☐ / ☐ | | | | |
| M8 Hardening + Release | ☐ / ☐ / ☐ | | | | |

### B.2 Feature Progress

| Feature | Milestone | Domain | Data | Presentation | Tests | Done |
|---|---|---|---|---|---|---|
| Authentication | M1 | ☐ | ☐ | ☐ | ☐ | ☐ |
| Home + Location | M2 | ☐ | ☐ | ☐ | ☐ | ☐ |
| Check-In | M3 | ☐ | ☐ | ☐ | ☐ | ☐ |
| Check-Out | M4 | ☐ | ☐ | ☐ | ☐ | ☐ |
| History + Detail | M5 | ☐ | ☐ | ☐ | ☐ | ☐ |
| Notifications | M5/M6 | ☐ | ☐ | ☐ | ☐ | ☐ |
| Profile | M5 | ☐ | ☐ | ☐ | ☐ | ☐ |
| Scheduler | M6 | n/a | ☐ | n/a | ☐ | ☐ |
| Admin | M7 | ☐ | ☐ | ☐ | ☐ | ☐ |
| Settings | M5/M8 | n/a | ☐ | ☐ | ☐ | ☐ |

### B.3 Backend Object Progress

| Object | Migration | Applied | RLS/Policy | Tested |
|---|---|---|---|---|
| schools | 0001 | ☐ | ☐ | ☐ |
| profiles | 0002 | ☐ | ☐ | ☐ |
| attendance (+unique) | 0003 | ☐ | ☐ | ☐ |
| notifications | 0004 | ☐ | ☐ | ☐ |
| holidays | 0005 | ☐ | ☐ | ☐ |
| leave_requests | 0006 | ☐ | ☐ | ☐ |
| triggers | 0007 | ☐ | n/a | ☐ |
| handle_new_user | 0008 | ☐ | n/a | ☐ |
| RLS enable | 0009 | ☐ | ☐ | ☐ |
| RLS policies | 0010 | ☐ | ☐ | ☐ |
| RPCs | 0011 | ☐ | n/a | ☐ |
| v_attendance_admin | 0012 | ☐ | inherit | ☐ |
| mv_monthly_stats | 0013 | ☐ | inherit | ☐ |
| storage buckets | 0014 | ☐ | ☐ | ☐ |
| pg_cron | 0015 | ☐ | n/a | ☐ |

### B.4 Quality Gate Status (per release commit)

| Gate | Pass? | Notes |
|---|---|---|
| Format | ☐ | |
| Analyze | ☐ | |
| Tests | ☐ | |
| Coverage ≥70% | ☐ | |
| Performance budgets | ☐ | |
| Security review (RLS/secrets) | ☐ | |
| Manual QA | ☐ | |
| Code review | ☐ | |

### B.5 Release Stage Status

| Stage | Entry criteria met | Exit criteria met | Date |
|---|---|---|---|
| Alpha (M0–M4) | ☐ | ☐ | |
| Internal (M5–M6) | ☐ | ☐ | |
| Beta (M7) | ☐ | ☐ | |
| Release Candidate (M8) | ☐ | ☐ | |
| Production | ☐ | ☐ | |

---

*End of Document — Go Attendance Development Roadmap v1.0*
