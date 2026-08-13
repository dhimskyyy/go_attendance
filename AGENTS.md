# Go Attendance — AI Agent Execution Rules (`AGENTS.md`)

**Project Name:** Go Attendance  
**Target Platform:** Mobile App (iOS / Flutter)  
**Backend:** Supabase (PostgreSQL, Auth, Storage, Realtime, Edge Functions)  
**Document Version:** 1.0  
**Status:** Active Directive for AI Coding Agents  
**Target Audience:** AI Coding Agents (Claude Code, Cursor, Windsurf, GitHub Copilot, Codex, OpenCode)

---

## 1. Executive Summary & Purpose

This document is the **master instruction manual and directive** for all AI coding agents working on the **Go Attendance** repository. 

As an AI agent, you are responsible for implementing, refactoring, and testing features for Go Attendance. You **must strictly follow** the architectural rules, security protocols, database constraints, coding standards, and milestone execution sequences defined in the PRD, TDD, and Development Roadmap.

### Core Objectives for AI Agents:
1. **Zero Architecture Drift:** Never violate Clean Architecture (Feature-First) or layer boundaries.
2. **Server-Authoritative Trust:** Never calculate or trust client-side attendance validity, time thresholds, or roles.
3. **Fail-Open Persistence, Fail-Closed Validity:** Record every attempt, but only grant valid status to compliant entries.
4. **Absolute Code Quality:** Ensure all generated code passes `flutter analyze` clean, adheres to Dart 3 standards, implements all 4 UI states, and maintains ≥ 70% test coverage (with ~100% coverage on attendance engine logic).

---

## 2. Tech Stack & Library Constraints

You MUST use ONLY the specified packages and technologies. Do NOT introduce alternative state management (e.g., Bloc, Provider), navigation frameworks (e.g., AutoRoute), or backend services.

| Layer / Concern | Tech / Package | Strict Guidelines |
|---|---|---|
| **Language** | Dart 3+ | Sound null safety, sealed classes for Failures, records for DTOs/tuples. |
| **Framework** | Flutter (latest stable) | Target iOS first. Maintain clean multi-platform compatibility. |
| **Backend** | Supabase Cloud | PostgreSQL + Auth + Storage + Realtime + Edge Functions. No custom backend API. |
| **State Management** | `flutter_riverpod` (v2) | Use `AsyncNotifier`, `Notifier`, `FutureProvider`, `StreamProvider`. |
| **Navigation** | `go_router` | Declarative routing, `ShellRoute` for bottom nav, role-based redirect guards. |
| **Offline Cache** | `hive` / `hive_flutter` | Typed boxes for read-caching DTOs only (never domain entities). |
| **Secure Storage** | `flutter_secure_storage` | Store Supabase refresh tokens in iOS Keychain. NEVER use SharedPreferences for tokens. |
| **Location & Maps** | `geolocator`, `google_maps_flutter` | High-accuracy streams during check-in; Haversine distance; mock location detection. |
| **Face Verification** | `google_mlkit_face_detection`, `camera` | Front camera, single face constraint, eye-open/smile liveness check. Always dispose detector. |
| **Charts** | `fl_chart` | Used exclusively in Admin module statistics. |
| **Functional Types** | `dartz` | Use `Either<Failure, T>` for all UseCase return types. |

---

## 3. Strict Architectural Rules (Clean Architecture - Feature-First)

The repository follows a **Feature-First Clean Architecture**. You must strictly adhere to the layer segregation and dependency flow rules.

```
lib/
├── app/                  # Application root (ProviderScope, MaterialApp.router, bootstrap)
├── core/                 # Config, error/failures, router, theme, utils, constants
├── services/             # Infrastructure SDK wrappers (Supabase, Location, Face, Storage, Cache, Notif)
├── shared/               # Reusable UI widgets (PrimaryButton, StatusChip, MiniMap, RealtimeClock, etc.)
└── features/             # Feature Slices
    └── <feature_name>/
        ├── domain/       # Entities, Value Objects, Repository Interfaces, UseCases (PURE DART ONLY)
        ├── data/         # DTO Models, Remote/Local DataSources, Repository Implementations
        └── presentation/ # Riverpod Providers/Controllers, Screens, Feature Widgets
```

### Mandatory Layer Rules:

1. **Domain Layer Independence (PURE DART):**
   - Files in `features/<feature_name>/domain/` MUST NEVER import Flutter, Supabase, Hive, Geolocator, or any IO package.
   - Domain contains only immutable Business Entities, Value Objects, Abstract Repository Contracts, and UseCases.
   
2. **Infrastructure Seam (`lib/services/`):**
   - All third-party SDK calls (Geolocator, ML Kit, Supabase, Hive, Local Notifications) MUST be encapsulated inside wrappers in `lib/services/`.
   - DataSources or UI components MUST NEVER import third-party SDKs directly.

3. **Dependency Flow (Inward Only):**
   - `Presentation` -> `Domain` <- `Data`.
   - Presentation NEVER imports Data directly (it consumes Data implementations via Riverpod provider overrides).
   - Domain depends on NOTHING outside itself.

4. **Four UI States Requirement:**
   - Every UI screen/component that consumes async data MUST handle and explicitly render all 4 states using Riverpod's `AsyncValue`:
     1. **Loading State:** Shimmer skeleton or centered spinner.
     2. **Empty State:** User-friendly message + optional CTA button.
     3. **Success State:** Rendered data view.
     4. **Error State:** Typed `Failure` message + manual "Retry" action button.

---

## 4. Server-Authoritative Logic & Trust Boundaries

The mobile client is an **untrusted environment**. You must observe the following trust boundaries:

```
[ UNTRUSTED CLIENT ]                                  [ TRUSTED SUPABASE ]
- Client Device Time   -------- OVERRIDDEN BY --------> Postgres now() (School Timezone)
- Client GPS Coords   ------ RE-VALIDATED BY -------> Postgres Geofence Re-calculation
- Client Status Claim  ------- OVERWRITTEN BY -------> Trigger: derive_attendance_status()
- Client Role Claim    ------- ENFORCED BY ----------> Row Level Security (RLS)
```

### Non-Negotiable Business Rules:

1. **Status Derivation:**
   - Do NOT determine whether an attendance attempt is `present` or `late` in Dart code for persistence.
   - The client sends raw advisory data (`check_in_lat`, `check_in_lng`, `distance_m`, `check_in_photo_url`).
   - PostgreSQL trigger `derive_attendance_status()` computes `is_late`, `status`, and `processing_status` using server time in the school's timezone.
2. **Geofence Enforcement:**
   - If `distance_m > 1000`, check-in MUST be rejected before face verification on the client and rejected again by `rpc_submit_check_in` with `OUT_OF_RANGE`. No attendance row is created. Show: "Anda berada di luar jangkauan, mohon coba lagi".
3. **One Row Per Day Limit:**
   - Prevent duplicate daily attempts using the DB constraint `UNIQUE (teacher_id, attendance_date)`.
   - Check-out MUST update the existing daily row, never create a second row.
4. **Time Windows (School Timezone):**
   - Earliest Check-In: **06:00** (client disables UI; server RPC rejects `< 06:00`).
   - On-Time Threshold: **07:15** (`<= 07:15` -> `present`, `> 07:15` -> `late`).
   - Check-Out Opens: **16:00** (client disables UI; server RPC rejects `< 16:00`).
   - Auto Check-Out: **04:00** next day (handled server-side by Edge Function `attendance-scheduler`).

---

## 5. Database & Security Governance

Every database operation must comply with Supabase Security and PostgreSQL best practices.

### 1. Row Level Security (RLS):
Every table created in `supabase/migrations/` MUST enable RLS in the same migration file:
```sql
ALTER TABLE public.<table_name> ENABLE ROW LEVEL SECURITY;
```

- **Teacher Policy:** Read/Write ONLY their own rows (`teacher_id = auth.uid()` or `id = auth.uid()`).
- **Admin Policy:** Read-Only access across their school (`school_id = admin.school_id`).
- **Service Role:** Reserved exclusively for Edge Functions (`attendance-scheduler`).

### 2. Migration Guidelines:
- Migrations must be numbered and forward-only: `supabase/migrations/0001_...sql` to `0015_...sql`.
- Always use `DROP POLICY IF EXISTS` before `CREATE POLICY` to ensure migrations are idempotent.
- Enums are implemented as `TEXT` with `CHECK` constraints (e.g. `status TEXT CHECK (status IN ('present','late','checked_out','auto_checkout'))`).

### 3. Secrets & API Keys:
- NEVER hardcode secrets or service-role keys in Dart code.
- Read configuration via compile-time `--dart-define` (`Env.fromDartDefine()`).
- Injected keys: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_MAPS_API_KEY`.

---

## 6. Sequential Milestone Execution Plan

You MUST execute tasks strictly following the milestone sequence. Do NOT skip milestones or implement future roadmap features (e.g., QR attendance, multi-school, shift management) during MVP build.

```
M0: Foundation ──► M1: Auth ──► M2: Home/GPS ──► M3: Check-In ──► M4: Check-Out
                                                                      │
M8: Hardening ◄── M7: Admin ◄── M6: Scheduler ◄── M5: History/Notif/Profile ◄┘
```

### Milestone Breakdown & Exit Criteria:

- **M0 — Foundation:**
  - Create full folder structure, `bootstrap.dart`, `app.dart`, core theme, error hierarchy, router config.
  - Run database migrations `0001` through `0015` (tables, RLS, triggers, RPCs, storage buckets).
  - *Exit Criteria:* App boots to Splash -> Login; RLS tests pass; `flutter analyze` clean.

- **M1 — Authentication:**
  - Implement Register, Login, Forgot Password, Session Restore, Logout.
  - Secure tokens in Keychain (`flutter_secure_storage`). Role-based route guard.
  - *Exit Criteria:* Teacher and Admin log in to separate spaces; session persists across restarts.

- **M2 — Home Dashboard & Location:**
  - Realtime ticking clock, time-aware greeting, today status card (cache-first read).
  - Geolocator integration, live distance readout, Google Maps mini-map.
  - *Exit Criteria:* Live GPS distance updates; offline banner shown when disconnected.

- **M3 — Check-In Engine & Face Verification:**
  - ML Kit face detection (single face, eye-open/smile liveness gate).
  - Storage photo upload (`attendance-photos`).
  - Call `rpc_submit_check_in`. Trigger derives `present`/`late` and `valid`/`failed_location`.
  - *Exit Criteria:* Successful check-in recorded; duplicates blocked by DB unique constraint.

- **M4 — Check-Out Engine:**
  - Time gate check (`>= 16:00`). Precondition check (same-day check-in exists).
  - Face verification capture -> Call `rpc_submit_check_out`. Trigger calculates `working_duration_min`.
  - *Exit Criteria:* Check-out disabled before 16:00; duration correctly computed.

- **M5 — History, Notifications, & Profile:**
  - Ranged history (daily/weekly/monthly/yearly) with pagination and Hive cache.
  - Realtime notifications stream + unread count badge.
  - Profile edit and avatar photo upload.
  - *Exit Criteria:* History paginates smoothly; notifications stream live updates.

- **M6 — Edge Function Scheduler:**
  - Deno Edge Function `attendance-scheduler` triggered via `pg_cron` every 15 minutes.
  - Sends `checkout_reminder` (20:00 - 04:00); performs `auto_checkout` at 04:00.
  - *Exit Criteria:* Idempotent execution; open records automatically closed at 04:00.

- **M7 — Admin Module:**
  - Dashboard headline metrics, realtime today attendance feed.
  - Teacher directory, recap date-range table, monthly statistics charts (`fl_chart`).
  - *Exit Criteria:* Admin views restricted to same school by RLS; realtime feed updates <= 5s.

- **M8 — Hardening & Quality Assurance:**
  - Finalize Hive cache-first read strategy. Accessibility audit (VoiceOver, touch targets >= 44pt).
  - Performance tuning (cold start <= 3s, check-in <= 20s). Full regression test suite.
  - *Exit Criteria:* All PRD Acceptance Criteria pass; test coverage >= 70% (engine ~100%).

---

## 7. Error Handling & Failure Hierarchy

Use cases MUST return `Either<Failure, T>`. Map all low-level exceptions (`PostgrestException`, `StorageException`, `LocationServiceDisabledException`) at the Repository boundary into typed `Failure` domain objects.

```dart
// Core Failure Hierarchy in lib/core/error/failures.dart
sealed class Failure {
  final String message;
  const Failure(this.message);
}

class NetworkFailure extends Failure { const NetworkFailure(super.message); }
class AuthFailure extends Failure { const AuthFailure(super.message); }
class PermissionFailure extends Failure { const PermissionFailure(super.message); }
class LocationFailure extends Failure { const LocationFailure(super.message); }
class FaceFailure extends Failure { const FaceFailure(super.message); }
class ServerFailure extends Failure { const ServerFailure(super.message); }
class CacheFailure extends Failure { const CacheFailure(super.message); }

class ValidationFailure extends Failure {
  final ValidationReason reason;
  const ValidationFailure(super.message, this.reason);
}

enum ValidationReason { tooEarly, tooLate, duplicate, noCheckIn, holiday, outOfRange }
```

### UI Error Mapping:
Presentation layer converts `Failure` into user-friendly UI actions:
- `PermissionFailure` -> Render "Open Settings" button deep link.
- `NetworkFailure` -> Render "You are offline" banner + Retry button.
- `ValidationFailure(duplicate)` -> Render "You have already checked in today." banner.

---

## 8. Definition of Done (DoD) & AI Code Review Checklist

Before completing any task, creating a commit, or submitting a Pull Request, you MUST verify the following checklist:

```
[ ] 1. Architecture: Domain layer has 0 external framework dependencies.
[ ] 2. Infrastructure: All SDK calls are strictly inside lib/services/.
[ ] 3. Security: RLS enabled on all modified/new tables with policy tests.
[ ] 4. Server Authority: Time, status, geofence, and duration derived server-side.
[ ] 5. State Handling: UI explicitly handles Loading, Empty, Success, and Error states.
[ ] 6. Error Model: UseCase returns Either<Failure, T>; no raw exceptions thrown to UI.
[ ] 7. Code Style: dart format . applied; flutter analyze produces 0 errors & 0 warnings.
[ ] 8. Test Coverage: Unit tests added for UseCases/Status logic; widget tests added for UI states.
[ ] 9. Documentation: Code includes doc comments citing PRD/TDD rule IDs where appropriate.
[ ] 10. Verification: Verified against Given/When/Then Acceptance Criteria in PRD Section 18.
```

---

## 9. Prohibited Actions & Agent Halt Conditions

### 🚫 STRICTLY FORBIDDEN:
1. **NO Client Status Logic:** Never calculate or assign `status = 'present'` or `status = 'late'` in Dart for persistence.
2. **NO Hardcoded Credentials/Keys:** Never commit service-role keys, passwords, or API keys in code.
3. **NO Direct SDK Calls in UI:** Never call `Supabase.instance`, `Geolocator`, or `GoogleMlKit` inside Flutter widgets or DataSources directly.
4. **NO Out-of-Scope Features:** Do NOT implement QR attendance, Shift management, Leave requests, or Dark Mode during MVP (M0-M8).
5. **NO Modifying Shipped Migrations:** Never edit a previously applied SQL migration file; write a new forward migration instead.

### 🛑 HALT & ASK THE HUMAN USER WHEN:
- Requirements in PRD/TDD appear ambiguous or conflicting.
- A database schema modification is required that breaks existing foreign key constraints.
- An external SDK or native iOS capability (Camera, Location) is blocked or missing entitlements.
- Test coverage falls below 70% and cannot be resolved without architectural refactoring.

---
*End of AGENTS.md — Master Directive for AI Coding Agents*
