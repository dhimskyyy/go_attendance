# Go Attendance — Technical Design Document (TDD)

**Project:** Go Attendance
**Platform:** Flutter (latest stable) · Target iOS
**Backend:** Supabase (PostgreSQL, Auth, Storage, Realtime, Edge Functions)
**State Management:** Riverpod · **Navigation:** GoRouter · **Offline:** Hive · **Secure Storage:** Flutter Secure Storage · **Maps:** Google Maps Flutter · **Location:** Geolocator · **Face:** Google ML Kit Face Detection
**Document Version:** 1.0
**Status:** Approved for Implementation
**Companion Document:** Go Attendance PRD v1.0 (single source of business truth)
**Audience:** Engineering, QA, and AI coding agents (Claude Code, Cursor, Windsurf, GitHub Copilot, Codex, OpenCode)

> This TDD converts every functional requirement in the PRD into a concrete technical implementation. It does **not** redefine business requirements. Where the PRD leaves ambiguity, this document makes the decision, always favoring the most scalable, secure, maintainable, and testable option. It is the definitive technical reference; agents must not invent architecture beyond what is written here.

---

## Table of Contents

1. [Technical Overview](#1-technical-overview)
2. [Application Architecture](#2-application-architecture)
3. [Folder Structure](#3-folder-structure)
4. [Feature Module Design](#4-feature-module-design)
5. [State Management](#5-state-management)
6. [Navigation Design](#6-navigation-design)
7. [Database Architecture](#7-database-architecture)
8. [Supabase Architecture](#8-supabase-architecture)
9. [Attendance Engine](#9-attendance-engine)
10. [Face Verification](#10-face-verification)
11. [Notification System](#11-notification-system)
12. [Offline Strategy](#12-offline-strategy)
13. [Security Design](#13-security-design)
14. [Error Handling Strategy](#14-error-handling-strategy)
15. [Logging & Monitoring](#15-logging--monitoring)
16. [Performance Optimization](#16-performance-optimization)
17. [Dependency Management](#17-dependency-management)
18. [Coding Standards](#18-coding-standards)
19. [Testing Strategy](#19-testing-strategy)
20. [CI/CD Strategy](#20-cicd-strategy)
21. [Environment Configuration](#21-environment-configuration)
22. [Technical Risks](#22-technical-risks)
23. [Future Scalability](#23-future-scalability)
24. [AI Development Guidelines](#24-ai-development-guidelines)

---

## 1. Technical Overview

### 1.1 System Architecture at a Glance

Go Attendance is a single-tenant-per-school mobile client backed entirely by Supabase. The Flutter app owns presentation and orchestration; Supabase owns identity, persistence, authorization, file storage, realtime fan-out, and all scheduled server logic. There is **no custom backend server** — every server-side behavior lives in PostgreSQL (constraints, triggers, functions, RLS) or in Supabase Edge Functions (Deno/TypeScript). This keeps the operational surface small and pushes trust boundaries into the database where they are enforceable.

```mermaid
graph TB
    subgraph Device["iOS Device"]
        UI["Flutter App<br/>(Presentation)"]
        DOM["Domain Layer<br/>(UseCases, Entities)"]
        DATA["Data Layer<br/>(Repositories, DataSources)"]
        HIVE[("Hive<br/>Offline Cache")]
        SEC[("Keychain<br/>Secure Storage")]
        MLK["ML Kit<br/>Face Detection"]
        GEO["Geolocator"]
        UI --> DOM --> DATA
        DATA --> HIVE
        DATA --> SEC
        DATA --> MLK
        DATA --> GEO
    end

    subgraph Supabase["Supabase Cloud"]
        AUTH["Supabase Auth<br/>(JWT / Refresh)"]
        PG[("PostgreSQL<br/>+ RLS + Triggers")]
        STOR["Storage<br/>(attendance-photos, avatars)"]
        RT["Realtime"]
        EF["Edge Functions<br/>(scheduler, validate, broadcast)"]
        CRON["pg_cron"]
    end

    DATA -->|"REST / Realtime / RPC"| AUTH
    DATA --> PG
    DATA --> STOR
    DATA --> RT
    DATA --> EF
    CRON --> EF
    EF --> PG
    RT --> PG

    style Device fill:#eef6ff,stroke:#4a90d9
    style Supabase fill:#eefaf0,stroke:#3aa76d
```

### 1.2 Technology Stack

| Concern | Technology | Rationale |
|---|---|---|
| UI toolkit | Flutter (stable) | Single codebase, iOS-first, strong widget testing. |
| Language | Dart 3 (sound null safety, records, sealed classes) | Sealed classes power the failure model; records simplify DTO mapping. |
| State | Riverpod (v2, code-gen optional) | Compile-safe DI, `AsyncValue`, disposable providers, testability. |
| Routing | GoRouter | Declarative routes, redirect-based guards, deep-linking. |
| Backend | Supabase | Auth + Postgres + Storage + Realtime + Edge Functions in one. |
| DB | PostgreSQL | RLS, triggers, constraints enforce business rules at the source of truth. |
| Offline | Hive | Fast, lightweight, typed boxes for cached reads. |
| Secure storage | flutter_secure_storage | iOS Keychain for tokens. |
| Maps | google_maps_flutter | Geofence visualization on check-in. |
| Location | geolocator | Position stream, distance, mock detection. |
| Face | google_mlkit_face_detection | On-device detection + liveness gating for MVP. |
| Charts | fl_chart | Admin statistics. |

### 1.3 Design Philosophy

1. **Server-authoritative integrity.** Any value that can be gamed on the client (time-based status, geofence validity, role) is decided by PostgreSQL or an Edge Function. The client mirrors logic only for responsiveness.
2. **Fail-open persistence, fail-closed validity.** Every attendance attempt is recorded; only compliant attempts are marked valid. Nothing is silently dropped.
3. **Feature-first Clean Architecture.** Dependencies point inward; the domain layer is framework-free and unit-testable without Flutter or Supabase.
4. **Explicit states everywhere.** Loading, empty, success, and error are first-class in every screen via `AsyncValue`.
5. **Typed failures, no silent catches.** A sealed `Failure` hierarchy crosses the data→presentation boundary; the UI maps each to a message and a recovery action.
6. **Offline-tolerant reads, online-authoritative writes (MVP).** Cached reads keep the app responsive; attendance writes require connectivity because the server must validate them. A durable offline write queue is designed but gated to a later phase.

### 1.4 Architectural Principles

- **Dependency Rule:** presentation → domain ← data. Domain depends on nothing outward.
- **Single Responsibility per layer:** UI renders and dispatches; use cases hold business orchestration; repositories abstract sources; datasources touch IO.
- **Interface Segregation:** repositories are defined as abstract interfaces in domain and implemented in data.
- **Inversion of Control:** Riverpod providers supply implementations; tests override them.
- **Immutability:** entities and state objects are immutable (`freezed`-style or const constructors + `copyWith`).
- **Determinism at the boundary:** all rule evaluation that matters is reproducible server-side.

### 1.5 Layer Responsibilities (summary)

| Layer | Owns | Must NOT |
|---|---|---|
| Presentation | Widgets, Riverpod notifiers/providers, routing | Contain business rules or call Supabase directly |
| Domain | Entities, repository interfaces, use cases, value objects | Import Flutter, Supabase, or any IO package |
| Data | Repository impls, datasources (remote/local), DTO models, mappers | Hold UI state or business orchestration |
| Core | Config, error/failure types, network, router, theme, utils | Depend on features |
| Shared | Reusable widgets/extensions | Contain feature-specific logic |
| Infrastructure | Thin wrappers over device/cloud SDKs (Supabase, Geolocator, ML Kit, Hive, notifications) | Encode business decisions |

### 1.6 Separation of Concerns

The check-in operation illustrates the flow across layers: a widget dispatches an intent to a Riverpod notifier (presentation), which invokes `SubmitCheckIn` (domain use case), which calls `AttendanceRepository` (domain interface). The implementation (data) gathers location via `LocationService`, a face capture via `FaceService`, uploads the photo via `StorageService`, and writes the row via `SupabaseAttendanceDataSource`. The server trigger re-derives status. Each concern is isolated and independently testable.

### 1.7 Trust Boundaries

A precise map of what is trusted where. Everything on the device is *untrusted* for integrity purposes; the database is the trust anchor.

```mermaid
flowchart TB
    subgraph Untrusted["Untrusted zone (device)"]
        CT[Client time]
        CG[Client GPS]
        CR[Client-claimed role]
        CS[Client-proposed status]
    end
    subgraph Trusted["Trusted zone (Supabase)"]
        ST[now() server time]
        SG[school geofence + distance recompute]
        SR[profiles.role via RLS]
        SD[trigger-derived status]
    end
    CT -.overridden by.-> ST
    CG -.re-validated by.-> SG
    CR -.ignored; enforced by.-> SR
    CS -.overwritten by.-> SD
```

The single most important consequence: **a compromised or manipulated client cannot forge a valid attendance record.** It can *attempt* one; the server will persist the attempt but derive the true status. This is why the engine (§9) always routes final decisions through the trigger and/or `rpc_submit_check_in`.

### 1.8 Why These Choices (decision log)

| Decision | Alternative rejected | Reason |
|---|---|---|
| Supabase-only backend | custom Node/Go API | fewer moving parts; RLS gives per-row authz for free; faster to production |
| RLS as authorization | app-layer checks | authz co-located with data; cannot be bypassed by a rogue client |
| Trigger-derived status | client-sent status | integrity; single derivation path; testable in SQL |
| One mutable daily row | separate in/out event rows | trivial duplicate prevention; simple duration; simple "today" query |
| Riverpod | Bloc | less boilerplate for async/DI; first-class `AsyncValue`; easy overrides in tests |
| Hive (cache) | Isar/Drift | lightweight for a read-cache; low ceremony; adequate for MVP |
| Online-authoritative writes | offline-first writes | attendance validity is inherently server-dependent; avoids trust holes in MVP |
| text+CHECK enums | native PG enums | additive evolution without `ALTER TYPE` migrations |


---

## 2. Application Architecture

### 2.1 Layered / Feature-First Clean Architecture

```mermaid
graph TD
    subgraph Presentation
        W[Widgets / Screens]
        N[Riverpod Notifiers / Providers]
    end
    subgraph Domain
        UC[UseCases]
        ENT[Entities / Value Objects]
        RIF[Repository Interfaces]
    end
    subgraph Data
        RIMPL[Repository Implementations]
        RDS[Remote DataSources]
        LDS[Local DataSources]
        DTO[DTO Models / Mappers]
    end
    subgraph Core
        CFG[Config]
        ERR[Error / Failures]
        NET[Network]
        RTR[Router]
        THM[Theme]
        UTL[Utils]
    end
    subgraph Infrastructure
        SB[SupabaseService]
        GEOS[LocationService]
        FACE[FaceService]
        HIVES[CacheService]
        NOTS[NotificationService]
        STORS[StorageService]
    end

    W --> N --> UC --> RIF
    RIF -.implemented by.-> RIMPL
    RIMPL --> RDS
    RIMPL --> LDS
    RIMPL --> DTO
    RDS --> SB
    RDS --> GEOS
    RDS --> FACE
    RDS --> STORS
    LDS --> HIVES
    N --> RTR
    RIMPL --> ERR
    UC --> ENT

    style Presentation fill:#eef6ff,stroke:#4a90d9
    style Domain fill:#fff7e6,stroke:#e0a44a
    style Data fill:#eefaf0,stroke:#3aa76d
    style Core fill:#f4f0ff,stroke:#8a6ad9
    style Infrastructure fill:#fdeef2,stroke:#d95a86
```

### 2.2 Presentation Layer

Responsible for rendering and user interaction only. Built from screens and small composable widgets. State is provided exclusively through Riverpod. Notifiers translate user intents into use-case calls and expose `AsyncValue<T>` so the widget tree renders loading/error/data uniformly. No widget imports Supabase, Geolocator, or Hive directly; it only reads providers. Navigation is triggered via GoRouter using typed route helpers.

### 2.3 Domain Layer

The framework-free heart of the app. Contains:
- **Entities** (`Attendance`, `Profile`, `School`, `NotificationItem`, `Holiday`) — immutable, no serialization concerns.
- **Value objects** (`GeoPoint`, `TimeWindow`, `AttendanceStatus`, `ProcessingStatus`) — encapsulate invariants.
- **Repository interfaces** — the domain's contract with the outside world.
- **UseCases** — one class per business operation, each exposing a single `call(...)` returning `Future<Either<Failure, T>>` (or `Result<T>`).

This layer never imports Flutter or any IO package, which makes it fully unit-testable in pure Dart and portable to a future web/desktop client.

### 2.4 Data Layer

Implements the domain repository interfaces. Components:
- **Repository implementations** orchestrate remote + local datasources and translate exceptions into typed `Failure`s.
- **Remote datasources** wrap Supabase calls (`from().select/insert/update`, `rpc`, `channel`, `storage`).
- **Local datasources** wrap Hive boxes for cached reads and the (future) pending-write queue.
- **DTO models** handle JSON (`fromJson`/`toJson`) and map to/from domain entities via explicit mappers, keeping serialization out of the domain.

### 2.5 Core Layer

Cross-cutting, feature-agnostic building blocks: environment/config, the sealed `Failure`/`AppException` hierarchy, connectivity, the GoRouter configuration and guards, theme/design tokens, and utilities (timezone-aware date helpers, Haversine, formatters). Core may be used by any feature but must not depend on any feature.

### 2.6 Shared Layer

Reusable, presentation-level widgets and Dart extensions that multiple features consume (`PrimaryButton`, `StatusChip`, `EmptyState`, `ErrorRetry`, `GpsIndicator`, `RealtimeClock`, etc.). Shared holds no business logic and no feature-specific state.

### 2.7 Infrastructure Layer

Thin, swappable wrappers around external SDKs — `SupabaseService`, `LocationService`, `FaceService`, `CacheService` (Hive), `StorageService`, `NotificationService`. These expose narrow, intention-revealing methods to datasources and hide SDK details, so replacing (say) ML Kit with a biometric recognizer, or Hive with Isar, touches exactly one wrapper.

### 2.8 Dependency Flow Rule (enforced)

```mermaid
flowchart LR
    P[Presentation] --> D[Domain]
    DA[Data] --> D
    P -. providers .-> DA
    D -.->|depends on nothing outward| X((∅))
```

Domain has zero outward dependencies. Presentation depends on domain and, through providers, wires in data implementations. Data depends on domain (to implement its interfaces) and on infrastructure. Any import that violates this is a review blocker (see §24 checklist).

### 2.9 End-to-End Data Flow (read path)

```mermaid
sequenceDiagram
    participant W as Widget
    participant P as Provider
    participant UC as UseCase
    participant R as RepositoryImpl
    participant L as LocalDataSource(Hive)
    participant Rm as RemoteDataSource(Supabase)
    W->>P: watch()
    P->>UC: call()
    UC->>R: getX()
    R->>L: cached?
    L-->>R: cached (stale)
    R-->>UC: Right(cached)
    UC-->>P: cached
    P-->>W: AsyncData(cached)
    R->>Rm: fetch fresh
    Rm-->>R: rows
    R->>L: write-through
    R-->>UC: Right(fresh)
    UC-->>P: fresh (re-emit)
    P-->>W: AsyncData(fresh)
```

The read path is cache-first then refresh; the write path (see §9) is online-authoritative and single-RPC. This asymmetry is intentional and is the core of the offline strategy.

### 2.10 Layer Anti-Patterns (forbidden)

| Anti-pattern | Why it's banned | Correct approach |
|---|---|---|
| Widget calls `Supabase.instance` | breaks Dependency Rule, untestable | go through provider → use case → repo |
| Domain imports `supabase_flutter` | couples core logic to a vendor | keep domain framework-free; map in data |
| Business rule only in Dart | client can be manipulated | enforce in trigger/RPC/RLS; mirror in client for UX only |
| `try/catch` that swallows errors | hidden failures | map to typed `Failure`, surface in UI |
| Feature A imports Feature B's `data` | tight coupling | communicate via domain/shared providers |
| SDK import outside `services/` | scatters vendor coupling | wrap in an infrastructure service |
| Storing tokens in Hive/prefs | insecure | `flutter_secure_storage` (Keychain) |

### 2.11 Module Buildability

Because features are self-contained slices depending only on domain contracts and shared code, each can be developed, tested, and reviewed independently. A feature's public surface is: its route(s), the providers it exposes for cross-feature reads (e.g., `todayAttendanceProvider`), and nothing else. This is what makes the AI development order in §24 safe — later milestones consume earlier ones only through these narrow surfaces.


---

## 3. Folder Structure

### 3.1 Complete Tree

```
go_attendance/
├── android/                      # (fast-follow; kept build-clean)
├── ios/                          # iOS runner, entitlements, Info.plist
├── assets/
│   ├── images/
│   ├── icons/
│   └── env/                      # non-secret config templates
├── test/                         # mirrors lib/ (see §19)
├── integration_test/
├── supabase/
│   ├── migrations/               # ordered SQL migrations
│   ├── functions/                # Edge Functions (Deno)
│   │   ├── attendance-scheduler/
│   │   ├── validate-attendance/
│   │   └── broadcast-announcement/
│   └── seed/                     # seed data (schools, holidays)
├── lib/
│   ├── main.dart                 # entrypoint (calls bootstrap)
│   ├── bootstrap.dart            # init Supabase, Hive, error zone
│   ├── app/
│   │   ├── app.dart              # root ProviderScope + MaterialApp.router
│   │   └── app_observer.dart     # Riverpod ProviderObserver (logging)
│   ├── core/
│   │   ├── config/
│   │   │   ├── env.dart          # dart-define readers
│   │   │   ├── supabase_config.dart
│   │   │   └── app_constants.dart
│   │   ├── error/
│   │   │   ├── failures.dart     # sealed Failure hierarchy
│   │   │   ├── exceptions.dart   # low-level exceptions
│   │   │   └── error_mapper.dart # exception -> Failure
│   │   ├── network/
│   │   │   └── connectivity_service.dart
│   │   ├── routing/
│   │   │   ├── app_router.dart   # GoRouter config
│   │   │   ├── routes.dart       # route name/path constants
│   │   │   └── guards.dart       # redirect logic
│   │   ├── theme/
│   │   │   ├── app_theme.dart
│   │   │   ├── colors.dart
│   │   │   ├── typography.dart
│   │   │   └── spacing.dart
│   │   ├── utils/
│   │   │   ├── date_time_utils.dart   # tz-aware helpers
│   │   │   ├── geo_utils.dart         # Haversine
│   │   │   ├── validators.dart
│   │   │   └── formatters.dart
│   │   ├── extensions/
│   │   │   ├── context_ext.dart
│   │   │   ├── datetime_ext.dart
│   │   │   └── async_value_ext.dart
│   │   └── constants/
│   │       ├── time_windows.dart      # 06:00/07:15/16:00/20:00/04:00 defaults
│   │       └── enums.dart             # AttendanceStatus, ProcessingStatus, NotifType
│   ├── services/                      # infrastructure wrappers
│   │   ├── supabase_service.dart
│   │   ├── location_service.dart
│   │   ├── face_service.dart
│   │   ├── storage_service.dart
│   │   ├── cache_service.dart         # Hive
│   │   └── notification_service.dart  # local notifications
│   ├── shared/
│   │   ├── widgets/
│   │   │   ├── primary_button.dart
│   │   │   ├── status_chip.dart
│   │   │   ├── gps_indicator.dart
│   │   │   ├── realtime_clock.dart
│   │   │   ├── empty_state.dart
│   │   │   ├── error_retry.dart
│   │   │   ├── face_overlay.dart
│   │   │   ├── mini_map.dart
│   │   │   ├── stat_card.dart
│   │   │   └── chart_panel.dart
│   │   └── providers/
│   │       ├── connectivity_provider.dart
│   │       └── clock_provider.dart
│   └── features/
│       ├── splash/
│       │   ├── presentation/
│       │   │   ├── screens/splash_screen.dart
│       │   │   └── providers/splash_provider.dart
│       ├── auth/
│       │   ├── data/
│       │   │   ├── datasources/auth_remote_datasource.dart
│       │   │   ├── models/profile_model.dart
│       │   │   └── repositories/auth_repository_impl.dart
│       │   ├── domain/
│       │   │   ├── entities/profile.dart
│       │   │   ├── repositories/auth_repository.dart
│       │   │   └── usecases/
│       │   │       ├── sign_in.dart
│       │   │       ├── register.dart
│       │   │       ├── forgot_password.dart
│       │   │       ├── restore_session.dart
│       │   │       └── sign_out.dart
│       │   └── presentation/
│       │       ├── providers/auth_providers.dart
│       │       ├── screens/{login,register,forgot_password}_screen.dart
│       │       └── widgets/
│       ├── home/
│       │   ├── domain/usecases/{get_today_status,get_monthly_summary}.dart
│       │   └── presentation/{screens,providers,widgets}/
│       ├── attendance/
│       │   ├── data/
│       │   │   ├── datasources/{attendance_remote_datasource,attendance_local_datasource}.dart
│       │   │   ├── models/attendance_model.dart
│       │   │   └── repositories/attendance_repository_impl.dart
│       │   ├── domain/
│       │   │   ├── entities/attendance.dart
│       │   │   ├── value_objects/{geo_point,time_window}.dart
│       │   │   ├── repositories/attendance_repository.dart
│       │   │   └── usecases/
│       │   │       ├── submit_check_in.dart
│       │   │       ├── submit_check_out.dart
│       │   │       ├── get_history.dart
│       │   │       └── get_attendance_detail.dart
│       │   └── presentation/
│       │       ├── providers/attendance_providers.dart
│       │       ├── screens/{check_in,check_out,history,attendance_detail}_screen.dart
│       │       └── widgets/
│       ├── face/
│       │   ├── domain/usecases/verify_face.dart
│       │   └── presentation/{screens/face_verification_screen.dart,providers,widgets}/
│       ├── notifications/
│       │   ├── data/{datasources,models,repositories}/
│       │   ├── domain/{entities,repositories,usecases}/
│       │   └── presentation/{screens,providers,widgets}/
│       ├── profile/
│       │   ├── data/{datasources,models,repositories}/
│       │   ├── domain/{entities,repositories,usecases}/
│       │   └── presentation/{screens,providers,widgets}/
│       ├── settings/
│       │   └── presentation/{screens,providers}/
│       └── admin/
│           ├── data/{datasources,models,repositories}/
│           ├── domain/{entities,repositories,usecases}/
│           └── presentation/
│               ├── providers/admin_providers.dart
│               ├── screens/{dashboard,today,teacher_list,teacher_detail,recap,statistics}_screen.dart
│               └── widgets/
└── pubspec.yaml
```

### 3.2 Folder Responsibilities

- **`app/`** — composition root: `ProviderScope`, `MaterialApp.router`, global observers. No business logic.
- **`core/config/`** — environment reading (via `--dart-define`), Supabase config, constants. Secrets never hardcoded.
- **`core/error/`** — the sealed `Failure` types, low-level `AppException`s, and the mapper that converts exceptions into failures at the repository boundary.
- **`core/network/`** — connectivity monitoring used to gate writes and drive banners.
- **`core/routing/`** — GoRouter config, route constants, and redirect guards (auth + role).
- **`core/theme/`** — colors, typography, spacing tokens; the single styling source.
- **`core/utils/`** — pure functions: timezone-aware date logic, Haversine distance, validators, formatters.
- **`core/extensions/`** — ergonomic extensions (`context.push`, `AsyncValue.whenData` helpers).
- **`core/constants/`** — enums and default time windows mirroring the DB.
- **`services/`** — infrastructure wrappers over SDKs; the only place SDKs are imported.
- **`shared/widgets/`** — reusable UI atoms/molecules shared across features.
- **`shared/providers/`** — app-wide providers (connectivity, clock).
- **`features/<name>/data|domain|presentation/`** — self-contained feature slices following Clean Architecture; a feature never reaches into another feature's `data` or `presentation`, only through shared/domain contracts.
- **`supabase/`** — migrations, Edge Functions, and seed data kept in-repo for reproducible environments.
- **`test/`, `integration_test/`** — mirror `lib/` (see §19).

### 3.3 Feature Slice Anatomy

Every feature under `features/<name>/` contains up to three slices, each with a fixed internal shape:

- **`domain/`** — `entities/` (immutable business objects), `value_objects/` (invariant-holding types), `repositories/` (abstract interfaces), `usecases/` (one class per operation). Pure Dart; no Flutter/Supabase imports.
- **`data/`** — `models/` (DTOs with `fromJson`/`toJson` + `toEntity`/`fromEntity`), `datasources/` (`*_remote_datasource.dart`, `*_local_datasource.dart`), `repositories/` (`*_repository_impl.dart` implementing the domain interface).
- **`presentation/`** — `providers/` (Riverpod notifiers/providers), `screens/` (route targets), `widgets/` (feature-local components). Reads providers, renders states, dispatches intents.

A feature may omit a slice it doesn't need (e.g., Settings has only `presentation/`), but when present, the shape is identical everywhere so agents and reviewers always know where a file belongs.

### 3.4 Test Mirroring

`test/` mirrors `lib/features/<name>/` so a use case at `features/attendance/domain/usecases/submit_check_in.dart` has its test at `test/features/attendance/submit_check_in_test.dart`. Shared fakes and fixtures live in `test/helpers/`. This 1:1 mapping makes coverage gaps obvious and lets agents locate or create the correct test file mechanically.

### 3.5 Import Direction Within Folders

Within a feature, presentation imports domain (for entities/use cases) and its own providers; data imports domain (to implement interfaces) and infrastructure services. Presentation never imports data directly — it obtains implementations through providers. Across features, only `domain` types and exposed providers (or `shared/`) may be imported. `core/` and `shared/` may be imported anywhere; nothing in `core/`/`shared/` imports a feature.


---

## 4. Feature Module Design

Every feature follows the same three-slice layout (`data`/`domain`/`presentation`). Below, each module lists responsibilities, dependencies, internal structure, communication, state flow, navigation, repository usage, use cases, and data sources.

### 4.1 Splash

- **Responsibilities:** brand moment; restore session; resolve initial route.
- **Dependencies:** `AuthRepository` (restore session), `ConnectivityService`, router.
- **Internal structure:** `SplashScreen` + `splashProvider` (an `AsyncNotifier<InitialRoute>`).
- **Communication:** reads restored session; emits a route decision.
- **State flow:** `loading → data(route)` or `error → /login`.
- **Navigation:** redirect to `/home`, `/admin`, or `/login`.
- **UseCases:** `RestoreSession`.
- **Data sources:** auth remote (token refresh) + secure storage.

```mermaid
sequenceDiagram
    participant S as SplashScreen
    participant P as splashProvider
    participant A as AuthRepository
    participant SB as Supabase Auth
    S->>P: watch()
    P->>A: restoreSession()
    A->>SB: recover session (refresh token from Keychain)
    SB-->>A: session or null
    A-->>P: profile(role) or null
    P-->>S: InitialRoute(home/admin/login)
    S->>S: context.go(route)
```

### 4.2 Authentication

- **Responsibilities:** register, login, forgot password, session lifecycle, logout, role resolution.
- **Dependencies:** `AuthRemoteDataSource` (Supabase Auth + `profiles`), `SecureStorage`.
- **Internal structure:** `auth_providers.dart` exposes `authControllerProvider` (`AsyncNotifier<AuthState>`) and `currentProfileProvider`.
- **Communication:** other features read `currentProfileProvider` for `id`, `role`, `school_id`.
- **State flow:** intents (`signIn`, `register`, …) → use case → `AsyncValue` result → router reacts.
- **Navigation:** on success, GoRouter redirect routes by role; on logout, back to `/login`.
- **Repository usage:** `AuthRepository` interface in domain; impl in data.
- **UseCases:** `SignIn`, `Register`, `ForgotPassword`, `RestoreSession`, `SignOut`.
- **Data sources:** `AuthRemoteDataSource` (signUp/signIn/recover/signOut + profile fetch/insert).

```mermaid
stateDiagram-v2
    [*] --> Unauthenticated
    Unauthenticated --> Authenticating: signIn/register
    Authenticating --> Authenticated: success
    Authenticating --> Unauthenticated: failure
    Authenticated --> Unauthenticated: signOut / session expired
    Authenticated --> [*]
```

### 4.3 Attendance

- **Responsibilities:** check-in, check-out, history, attendance detail; the app's core value.
- **Dependencies:** `LocationService`, `FaceService`, `StorageService`, `AttendanceRemoteDataSource`, `AttendanceLocalDataSource` (cache), `HolidayRepository` (eligibility).
- **Internal structure:** `attendance_providers.dart` with `checkInControllerProvider`, `checkOutControllerProvider`, `historyProvider(range)`, `attendanceDetailProvider(id)`, plus `todayAttendanceProvider`.
- **Communication:** Home reads `todayAttendanceProvider`; Admin reads its own repository for cross-teacher data.
- **State flow:** check-in orchestrates location → face → upload → submit; server derives status; local cache updated.
- **Navigation:** `/checkin` → `/face` → success → `/home`; `/history` → `/attendance/:id`.
- **Repository usage:** `AttendanceRepository` (submitCheckIn/submitCheckOut/getToday/getHistory/getDetail).
- **UseCases:** `SubmitCheckIn`, `SubmitCheckOut`, `GetHistory`, `GetAttendanceDetail`, `GetTodayStatus`.
- **Data sources:** remote (Supabase table + RPC), local (Hive today/history cache).

### 4.4 History

Part of the attendance feature namespace but documented distinctly:
- **Responsibilities:** ranged browsing (daily/weekly/monthly/yearly), filter by status, search by date, open detail.
- **State flow:** `historyProvider` is an `AsyncNotifier` keyed by a `HistoryRange` value object; pagination via `.fetchMore()`.
- **Repository usage:** `getHistory(range, {cursor})`.
- **Caching:** last page per range cached in Hive for instant re-open (marked stale until refresh).

### 4.5 Notification

- **Responsibilities:** in-app feed, read status, type-based rendering, realtime insert, local notification display.
- **Dependencies:** `NotificationRemoteDataSource` (table + realtime), `NotificationService` (local display).
- **Internal structure:** `notificationsProvider` (`StreamNotifier`) subscribed to the user's rows; `unreadCountProvider` derived.
- **Communication:** badge count consumed by shell; deep links route to related records.
- **UseCases:** `GetNotifications`, `MarkAsRead`, `MarkAllRead`.
- **Data sources:** remote (Supabase realtime channel filtered by `user_id`).

### 4.6 Profile

- **Responsibilities:** view identity, edit mutable fields, change password, avatar upload, logout.
- **Dependencies:** `ProfileRemoteDataSource`, `StorageService` (avatar), `AuthRepository` (password/logout).
- **UseCases:** `GetProfile`, `UpdateProfile`, `ChangePassword`.
- **State flow:** optimistic update with rollback on failure.
- **Data sources:** remote (`profiles` row), storage (`avatars` bucket).

### 4.7 Admin Dashboard

- **Responsibilities:** dashboard headline stats, today's attendance (realtime), teacher list/detail, recap, monthly statistics/charts, search/filter — all read-only in MVP.
- **Dependencies:** `AdminRemoteDataSource` (school-scoped queries + realtime), `fl_chart`.
- **Internal structure:** `admin_providers.dart` with `adminDashboardProvider`, `todayAttendanceAdminProvider` (stream), `teacherListProvider`, `teacherDetailProvider(id)`, `recapProvider(range)`, `monthlyStatsProvider(month)`.
- **Communication:** relies on RLS for school isolation; no client-side privilege.
- **UseCases:** `GetDashboard`, `GetTodayAttendance`, `ListTeachers`, `GetTeacherDetail`, `GetRecap`, `GetMonthlyStats`.
- **Data sources:** remote (aggregated queries / RPC / views).

### 4.8 Settings

- **Responsibilities:** app preferences (notification toggle, about, cache clear); scaffolding for future dark mode / language.
- **Dependencies:** `CacheService`, `NotificationService`.
- **State flow:** simple `Notifier<SettingsState>` persisted in Hive.

### 4.9 Cross-Feature Communication

Features communicate only through domain contracts and shared providers — never by importing another feature's `data` or `presentation`. `currentProfileProvider` (auth) and `connectivityProvider` (shared) are the primary cross-cutting reads. This keeps modules independently buildable and testable.

```mermaid
graph LR
    AUTH[auth: currentProfileProvider] --> HOME[home]
    AUTH --> ATT[attendance]
    AUTH --> ADMIN[admin]
    CONN[shared: connectivityProvider] --> ATT
    CONN --> HOME
    ATT --> NOTIF[notifications]
    ATT --> HISTORY[history]
```

---
### 4.9.1 Presentation Wiring per Feature

Concrete widget-to-provider wiring so agents build screens uniformly.

**Auth — LoginScreen**
```dart
class LoginScreen extends ConsumerWidget {
  @override
  Widget build(context, ref) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(body: Form(child: Column(children: [
      EmailField(onChanged: ...), PasswordField(onChanged: ...),
      PrimaryButton(
        label: 'Login',
        loading: state.isLoading,
        onPressed: state.isLoading ? null : () =>
            ref.read(authControllerProvider.notifier).signIn(email, password),
      ),
      TextButton(onPressed: () => context.pushNamed(Routes.forgot), child: Text('Forgot password?')),
      TextButton(onPressed: () => context.pushNamed(Routes.register), child: Text('Register')),
    ])));
  }
}
```
Router redirect (not the screen) performs role routing when `currentProfileProvider` changes.

**Home — HomeScreen** watches: `clockProvider` (ticking), `currentProfileProvider` (greeting), `todayAttendanceProvider` (status card), `locationStreamProvider` + `schoolProvider` (GPS + distance), `monthlySummaryProvider` (chips). The primary button reads today's status and time to choose Check-In vs Check-Out and its enabled state; the disabled reason is rendered beneath.

**Attendance — CheckInScreen** watches `checkInControllerProvider`; renders `MiniMap` (school circle + user pin from `locationStreamProvider`), a live distance readout, and a Continue button gated by time + permission. On tap it routes to `/face`; the face result triggers `controller.submit()`; on `AsyncData` it navigates to a success screen then pops to Home.

**History — HistoryScreen** watches `historyProvider(range)`; a segmented control switches the `HistoryRange`; a status filter and date search refine; list uses `ListView.builder` with `HistoryListItem`; scrolling near the end calls `.fetchMore()`.

**Notifications — NotificationsScreen** watches `notificationsProvider` (stream); unread bolded via `StatusChip`; tap → `markRead` + deep-link route; `unreadCountProvider` feeds the shell badge.

**Profile — ProfileScreen** watches `profileProvider`; Edit/Change-Password route to sub-screens; Logout confirms then calls `authController.signOut()`.

**Admin — DashboardScreen** watches `adminDashboardProvider` (headline `StatCard`s) and `todayAttendanceAdminProvider` (realtime feed). Teacher list/detail, recap, and stats screens each watch their respective providers and render with shared components (`StatCard`, `ChartPanel`, `EmptyState`, `ErrorRetry`).

### 4.9.2 Feature Communication Contracts

- Home never queries attendance directly; it depends on `todayAttendanceProvider` exposed by the attendance feature's presentation layer (a public provider).
- Admin never reads teacher-owned providers; it uses `AdminRepository` whose queries are school-scoped and RLS-guarded.
- Notifications deep-link into attendance detail by id; the attendance feature exposes `attendanceDetailProvider(id)` for that route.


### 4.10 Domain Contracts (entities, value objects, repositories, use cases)

These signatures are normative. Agents implement exactly these interfaces; only internal details are open.

**Entities (domain, immutable):**

```dart
class Profile {
  final String id;            // == auth.users.id
  final String schoolId;
  final UserRole role;        // teacher | admin
  final String fullName;
  final String? nip;
  final String? phone;
  final String email;
  final String? position;
  final String? avatarUrl;
  final bool isActive;
  const Profile({...});
  Profile copyWith({...});
}

class Attendance {
  final String id;
  final String teacherId;
  final String schoolId;
  final DateTime attendanceDate;   // school-local date
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final AttendanceStatus status;   // present|late|checked_out|auto_checkout
  final bool isLate;
  final ProcessingStatus processingStatus; // valid|failed_location
  final GeoPoint? checkInPoint;
  final GeoPoint? checkOutPoint;
  final int? distanceM;
  final String? checkInPhotoUrl;
  final String? checkOutPhotoUrl;
  final int? workingDurationMin;
  const Attendance({...});
  bool get isValid => processingStatus == ProcessingStatus.valid;
  bool get isOpen => checkInAt != null && checkOutAt == null;
}

class School {
  final String id;
  final String name;
  final GeoPoint location;
  final int allowedRadiusM;
  final String timezone;         // IANA
  final TimeOfDay checkinStart;  // 06:00
  final TimeOfDay ontimeThreshold; // 07:15
  final TimeOfDay checkoutStart; // 16:00
  const School({...});
}

class NotificationItem {
  final String id;
  final String userId;
  final NotificationType type;
  final String title;
  final String? body;
  final String? relatedAttendanceId;
  final bool isRead;
  final DateTime createdAt;
  const NotificationItem({...});
}
```

**Value objects:**

```dart
class GeoPoint {
  final double lat;
  final double lng;
  const GeoPoint(this.lat, this.lng);
  double distanceTo(GeoPoint other); // Haversine, meters
}

enum UserRole { teacher, admin }
enum AttendanceStatus { present, late, checkedOut, autoCheckout }
enum ProcessingStatus { valid, failedLocation }
enum NotificationType {
  attendanceSuccess, lateAttendance, outsideRadius,
  checkoutReminder, autoCheckout, systemAnnouncement
}

sealed class HistoryRange {
  const HistoryRange();
  factory HistoryRange.day(DateTime d) = _DayRange;
  factory HistoryRange.week(DateTime anchor) = _WeekRange;
  factory HistoryRange.month(int year, int month) = _MonthRange;
  factory HistoryRange.year(int year) = _YearRange;
}
```

**Repository interfaces (domain):**

```dart
abstract interface class AuthRepository {
  Future<Either<Failure, Profile>> signIn(String email, String password);
  Future<Either<Failure, Unit>> register(RegisterInput input);
  Future<Either<Failure, Unit>> forgotPassword(String email);
  Future<Either<Failure, Profile?>> restoreSession();
  Future<Either<Failure, Unit>> signOut();
  Stream<Profile?> authChanges();
}

abstract interface class AttendanceRepository {
  Future<Either<Failure, Attendance>> submitCheckIn(CheckInInput input);
  Future<Either<Failure, Attendance>> submitCheckOut(CheckOutInput input);
  Future<Either<Failure, Attendance?>> getTodayStatus();
  Future<Either<Failure, List<Attendance>>> getHistory(HistoryRange range, {String? cursor});
  Future<Either<Failure, Attendance>> getDetail(String id);
}

abstract interface class NotificationRepository {
  Stream<List<NotificationItem>> watch();
  Future<Either<Failure, Unit>> markRead(String id);
  Future<Either<Failure, Unit>> markAllRead();
}

abstract interface class ProfileRepository {
  Future<Either<Failure, Profile>> getProfile();
  Future<Either<Failure, Profile>> updateProfile(ProfileUpdate update);
  Future<Either<Failure, Unit>> changePassword(String current, String next);
}

abstract interface class AdminRepository {
  Future<Either<Failure, AdminDashboard>> getDashboard();
  Stream<List<Attendance>> watchToday();
  Future<Either<Failure, List<Profile>>> listTeachers({String? query, String? cursor});
  Future<Either<Failure, TeacherDetail>> getTeacherDetail(String id);
  Future<Either<Failure, Recap>> getRecap(DateRange range);
  Future<Either<Failure, List<MonthlyStat>>> getMonthlyStats(int year, int month);
}
```

**UseCase shape (all use cases follow this):**

```dart
class SubmitCheckIn {
  final AttendanceRepository repo;
  const SubmitCheckIn(this.repo);
  Future<Either<Failure, Attendance>> call(CheckInInput input) =>
      repo.submitCheckIn(input);
}
```

**Input DTOs (domain-level, not JSON):**

```dart
class CheckInInput {
  final GeoPoint point;
  final int distanceM;
  final String photoUrl;   // already uploaded
  const CheckInInput({required this.point, required this.distanceM, required this.photoUrl});
}
class CheckOutInput {
  final String attendanceId;
  final GeoPoint point;
  final String photoUrl;
  const CheckOutInput({...});
}
class RegisterInput {
  final String fullName, email, password, nip, phone, schoolId;
  const RegisterInput({...});
}
```

### 4.11 Data Contracts (DTO mapping)

DTOs live in data and map to/from entities via explicit mappers. Example:

```dart
class AttendanceModel {
  // fields mirror DB columns (snake_case via json keys)
  factory AttendanceModel.fromJson(Map<String, dynamic> j) => ...;
  Map<String, dynamic> toInsertJson() => { // advisory only
    'teacher_id': teacherId, 'school_id': schoolId,
    'attendance_date': date, 'check_in_at': checkInAt?.toUtc().toIso8601String(),
    'check_in_lat': lat, 'check_in_lng': lng, 'distance_m': distanceM,
    'check_in_photo_url': photoUrl, 'status': 'present',
  };
  Attendance toEntity() => Attendance(...);
  static AttendanceModel fromEntity(Attendance a) => ...;
}
```

Mapping rules: the client never sends `processing_status`, `is_late`, or a final `status` it expects to be honored — those are server-derived. `toInsertJson` provides advisory values only; the client re-reads the returned row as truth.

### 4.12 Service Contracts (infrastructure)

```dart
abstract interface class LocationService {
  Future<GeoPoint> current();               // throws LocationException
  Stream<GeoPoint> stream();
  bool get isMockedLast;                     // last reading mocked?
}
abstract interface class FaceService {
  Future<FaceResult> verify();              // {passed, jpegBytes}
}
abstract interface class StorageService {
  Future<String> uploadAttendancePhoto(String teacherId, DateTime date, String kind, Uint8List bytes);
  Future<String> signedUrl(String path);
}
abstract interface class CacheService {
  Future<void> putToday(AttendanceModel? m);
  AttendanceModel? getToday();
  Future<void> putProfile(ProfileModel m);
  ProfileModel? getProfile();
  // history pages, settings, (phase 2) pending queue
}
abstract interface class NotificationService {
  Future<void> init();
  Future<void> showLocal(String title, String body, {String? route});
}
```

These interfaces are the only seam SDKs are allowed to cross. Swapping an SDK (ML Kit → recognizer, Hive → Isar) reimplements one interface.


## 5. State Management

### 5.1 Riverpod Strategy

Riverpod is the single source of runtime state and dependency injection. Providers are grouped per feature in a `providers/` folder. We prefer **`AsyncNotifier`/`Notifier`** (Riverpod 2) for owned state, **`FutureProvider`** for one-shot reads, and **`StreamProvider`/`StreamNotifier`** for realtime. Code generation (`riverpod_generator`) is recommended for type-safety and to standardize naming, but hand-written providers are acceptable if consistent.

### 5.2 Provider Hierarchy

```mermaid
graph TD
    ENV[envProvider] --> SB[supabaseServiceProvider]
    SB --> AUTHREPO[authRepositoryProvider]
    SB --> ATTREPO[attendanceRepositoryProvider]
    SB --> NOTREPO[notificationRepositoryProvider]
    SB --> ADMREPO[adminRepositoryProvider]
    LOC[locationServiceProvider] --> ATTREPO
    FACE[faceServiceProvider] --> ATTREPO
    STOR[storageServiceProvider] --> ATTREPO
    HIVE[cacheServiceProvider] --> ATTREPO

    AUTHREPO --> AUTHCTRL[authControllerProvider]
    AUTHCTRL --> PROFILE[currentProfileProvider]
    ATTREPO --> TODAY[todayAttendanceProvider]
    ATTREPO --> HIST[historyProvider.family]
    ATTREPO --> CIN[checkInControllerProvider]
    ATTREPO --> COUT[checkOutControllerProvider]
    NOTREPO --> NOTIF[notificationsProvider]
    ADMREPO --> DASH[adminDashboardProvider]
```

### 5.3 Provider Types by Use Case

| State need | Provider type | Example |
|---|---|---|
| DI singletons (services/repos) | `Provider` | `attendanceRepositoryProvider` |
| One-shot async read | `FutureProvider` | `getMonthlySummaryProvider` |
| Realtime stream | `StreamProvider` / `StreamNotifier` | `notificationsProvider`, `todayAttendanceAdminProvider` |
| Owned mutable async state | `AsyncNotifier` | `checkInControllerProvider` |
| Owned sync state | `Notifier` | `settingsProvider` |
| Parameterized | `.family` | `historyProvider(range)`, `attendanceDetailProvider(id)` |
| Derived | `Provider` reading others | `unreadCountProvider` |

### 5.4 Naming Convention

- Providers end with `Provider`: `authControllerProvider`, `todayAttendanceProvider`.
- Controllers (notifiers holding intents) end with `Controller`: `CheckInController`.
- Families take a typed argument object, never positional primitives: `historyProvider(HistoryRange.month(...))`.
- Repository/service providers expose the **interface** type, not the impl.

### 5.5 State Flow (check-in example)

```mermaid
sequenceDiagram
    participant UI as CheckInScreen
    participant C as checkInControllerProvider
    participant UC as SubmitCheckIn
    participant R as AttendanceRepository
    participant LOC as LocationService
    participant F as FaceService
    participant ST as StorageService
    participant DS as Remote DataSource

    UI->>C: submit()
    C->>C: state = AsyncLoading
    C->>UC: call(params)
    UC->>R: submitCheckIn(input)
    R->>LOC: currentPosition()
    LOC-->>R: position + distance
    R->>F: verifyFace()
    F-->>R: faceOk + imageBytes
    R->>ST: upload(photo)
    ST-->>R: photoUrl
    R->>DS: insert attendance (advisory fields)
    DS-->>R: persisted row (server-derived status)
    R-->>UC: Right(Attendance)
    UC-->>C: Right(Attendance)
    C->>C: state = AsyncData(attendance)
    C->>UI: success -> navigate
```

### 5.6 Dependency Injection

All wiring is Riverpod overrides. `main`/`bootstrap` seeds `envProvider` and `supabaseServiceProvider`; everything else derives from those. Tests override repository/service providers with fakes via `ProviderScope(overrides: [...])`.

### 5.7 Caching & Refresh

- Reads cache to Hive through the repository (write-through on fetch).
- Providers expose `ref.invalidate()` / `.refresh()` for pull-to-refresh.
- `todayAttendanceProvider` invalidates after a successful check-in/out.
- Realtime providers auto-update; no manual refresh needed.

### 5.8 Error & Loading Handling

Every async provider yields `AsyncValue<T>`; screens render via `.when(data/error/loading)`. Errors are typed `Failure`s surfaced through an `AsyncValue.error`, mapped to user messages by an `async_value_ext.dart` helper that also chooses the recovery affordance (retry, open settings).

### 5.9 Reference Provider Implementations

```dart
// DI roots
final envProvider = Provider<Env>((ref) => throw UnimplementedError('override in bootstrap'));
final supabaseServiceProvider = Provider<SupabaseService>((ref) =>
    SupabaseService(ref.watch(envProvider)));

// service providers
final locationServiceProvider = Provider<LocationService>((ref) => GeolocatorLocationService());
final faceServiceProvider = Provider<FaceService>((ref) => MlKitFaceService());
final storageServiceProvider = Provider<StorageService>((ref) =>
    SupabaseStorageService(ref.watch(supabaseServiceProvider)));
final cacheServiceProvider = Provider<CacheService>((ref) => HiveCacheService());

// repository providers (expose interface types)
final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) =>
    AttendanceRepositoryImpl(
      remote: AttendanceRemoteDataSource(ref.watch(supabaseServiceProvider)),
      local: AttendanceLocalDataSource(ref.watch(cacheServiceProvider)),
      location: ref.watch(locationServiceProvider),
      face: ref.watch(faceServiceProvider),
      storage: ref.watch(storageServiceProvider),
      connectivity: ref.watch(connectivityProvider.notifier),
    ));

// today status (auto-refreshes after check-in/out via invalidation)
final todayAttendanceProvider = FutureProvider.autoDispose<Attendance?>((ref) async {
  final repo = ref.watch(attendanceRepositoryProvider);
  final res = await repo.getTodayStatus();
  return res.fold((f) => throw f, (a) => a);
});

// check-in controller (owned async state)
class CheckInController extends AutoDisposeAsyncNotifier<Attendance?> {
  @override
  Future<Attendance?> build() async => null; // idle
  Future<void> submit() async {
    state = const AsyncLoading();
    final repo = ref.read(attendanceRepositoryProvider);
    // repo internally orchestrates location -> face -> upload -> rpc
    final res = await repo.submitCheckIn(await _gather());
    state = res.fold(
      (f) => AsyncError(f, StackTrace.current),
      (a) { ref.invalidate(todayAttendanceProvider); return AsyncData(a); },
    );
  }
}
final checkInControllerProvider =
    AutoDisposeAsyncNotifierProvider<CheckInController, Attendance?>(CheckInController.new);
```

### 5.10 Rebuild Minimization

Widgets use `ref.watch(provider.select((s) => s.field))` to subscribe to the narrowest slice. The realtime clock is its own leaf widget so its per-second rebuild never touches the status card or GPS meter. Lists use `.select` on item identity to avoid whole-list rebuilds on single-row realtime updates.

### 5.11 Caching & Invalidation Rules

| Provider | Cache source | Invalidated by |
|---|---|---|
| `todayAttendanceProvider` | Hive `today_box` then remote | successful check-in/out, pull-to-refresh, day rollover |
| `historyProvider(range)` | Hive `history_box` page then remote | pull-to-refresh, new attendance in range |
| `profileProvider` | Hive `profile_box` then remote | profile update, avatar change |
| `notificationsProvider` | realtime only | n/a (live) |
| `adminDashboardProvider` | remote (cached in-memory briefly) | pull-to-refresh, realtime today change |

`ref.invalidate` is preferred over manual state mutation for cross-provider effects (e.g., a check-in invalidates today + monthly summary), keeping a single source of truth per provider.

### 5.12 Error Propagation Contract

Repositories return `Either<Failure, T>`; providers convert a `Left(failure)` into `AsyncError(failure)` so the UI's `.when(error:)` receives a typed `Failure`, never a raw exception. Providers never `throw` untyped errors. This contract is what lets the `async_value_ext.dart` mapper (§14.5) render consistent, actionable error UI across every screen without per-screen error handling code.



---

## 6. Navigation Design

### 6.1 GoRouter Configuration

A single `GoRouter` in `core/routing/app_router.dart`, driven by a `routerProvider` so it can read auth state for redirects. Routes are declared with `name` + `path` constants from `routes.dart`. A `ShellRoute` provides the bottom-nav shell per role.

### 6.2 Route Tree

```mermaid
graph TD
    ROOT["/"] --> SPLASH["/splash"]
    ROOT --> LOGIN["/login"]
    ROOT --> REG["/register"]
    ROOT --> FORGOT["/forgot"]
    ROOT --> TSHELL["Teacher Shell"]
    ROOT --> ASHELL["Admin Shell"]

    TSHELL --> HOME["/home"]
    TSHELL --> HIST["/history"]
    TSHELL --> NOTIF["/notifications"]
    TSHELL --> PROF["/profile"]
    HOME --> CIN["/checkin"]
    HOME --> COUT["/checkout"]
    CIN --> FACE["/face"]
    COUT --> FACE
    HIST --> DETAIL["/attendance/:id"]
    PROF --> EDIT["/profile/edit"]
    PROF --> PASS["/profile/password"]
    PROF --> SET["/settings"]

    ASHELL --> DASH["/admin"]
    ASHELL --> TODAY["/admin/today"]
    ASHELL --> TEACHERS["/admin/teachers"]
    ASHELL --> RECAP["/admin/recap"]
    ASHELL --> STATS["/admin/stats"]
    TEACHERS --> TDETAIL["/admin/teacher/:id"]
    TODAY --> ADETAIL["/attendance/:id"]
```

### 6.3 Authentication Guard & Role-Based Redirect

```mermaid
flowchart TD
    A[Any navigation] --> B{session valid?}
    B -- no --> C{route public?}
    C -- yes --> P[allow login/register/forgot]
    C -- no --> L[redirect /login]
    B -- yes --> D{profile.role}
    D -- teacher --> E{route in teacher space?}
    D -- admin --> F{route in admin space?}
    E -- yes --> ALLOW1[allow]
    E -- no --> H[redirect /home]
    F -- yes --> ALLOW2[allow]
    F -- no --> G[redirect /admin]
```

The `redirect` callback reads `currentProfileProvider`. Unauthenticated users hitting a guarded route are sent to `/login`; authenticated users hitting the wrong role space are sent to their home. Deep links are preserved through `GoRouterState.uri` and re-applied after login when permitted.

### 6.4 Deep Linking Strategy

- Universal links map to routes (`/attendance/:id`, `/notifications`).
- A pending deep link captured pre-auth is stored transiently and replayed after successful login if the role permits.
- Notification taps carry a `route` payload consumed by `NotificationService` → router.

### 6.5 Navigation Rules

- Screens never construct routes ad hoc; they use `routes.dart` constants and typed helpers.
- Back-stack for modal flows (check-in/out, face) is popped to Home on success to avoid re-entry.
- Role space is enforced both by redirect and by the shell that is built for the resolved role.

### 6.6 Reference Router (Dart)

```dart
final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authControllerProvider);
  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: GoRouterRefreshStream(ref.watch(authControllerProvider.notifier).stream),
    redirect: (context, state) {
      final profile = ref.read(currentProfileProvider);
      final loggingIn = _publicRoutes.contains(state.matchedLocation);
      if (profile == null) return loggingIn ? null : Routes.login;
      // authenticated: keep users in their role space
      final inAdmin = state.matchedLocation.startsWith('/admin');
      if (profile.role == UserRole.admin && !inAdmin && !_shared(state)) return Routes.adminHome;
      if (profile.role == UserRole.teacher && inAdmin) return Routes.home;
      if (loggingIn) return profile.role == UserRole.admin ? Routes.adminHome : Routes.home;
      return null; // allow
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(path: Routes.login, builder: (_, __) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, __) => const RegisterScreen()),
      GoRoute(path: Routes.forgot, builder: (_, __) => const ForgotPasswordScreen()),
      ShellRoute(builder: (_, __, child) => TeacherShell(child: child), routes: [
        GoRoute(path: Routes.home, builder: (_, __) => const HomeScreen()),
        GoRoute(path: Routes.history, builder: (_, __) => const HistoryScreen()),
        GoRoute(path: Routes.notifications, builder: (_, __) => const NotificationsScreen()),
        GoRoute(path: Routes.profile, builder: (_, __) => const ProfileScreen()),
      ]),
      GoRoute(path: Routes.checkin, builder: (_, __) => const CheckInScreen()),
      GoRoute(path: Routes.checkout, builder: (_, __) => const CheckOutScreen()),
      GoRoute(path: Routes.face, builder: (_, __) => const FaceVerificationScreen()),
      GoRoute(path: '/attendance/:id', builder: (_, s) =>
          AttendanceDetailScreen(id: s.pathParameters['id']!)),
      ShellRoute(builder: (_, __, child) => AdminShell(child: child), routes: [
        GoRoute(path: Routes.adminHome, builder: (_, __) => const AdminDashboardScreen()),
        GoRoute(path: '/admin/today', builder: (_, __) => const AdminTodayScreen()),
        GoRoute(path: '/admin/teachers', builder: (_, __) => const TeacherListScreen()),
        GoRoute(path: '/admin/teacher/:id', builder: (_, s) =>
            TeacherDetailScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/admin/recap', builder: (_, __) => const RecapScreen()),
        GoRoute(path: '/admin/stats', builder: (_, __) => const StatisticsScreen()),
      ]),
    ],
  );
});
```

### 6.7 Deep Link Replay

A deep link arriving while unauthenticated is stored in a transient `pendingDeepLinkProvider`. After successful login, the redirect consults it and, if the resolved role permits the target, navigates there once and clears it. Notification taps set the same provider before the router evaluates, so a `checkout_reminder` tap lands on `/checkout` (if still valid) or the attendance detail.


---

## 7. Database Architecture

### 7.1 Naming & Convention

- Tables: `snake_case`, plural (`profiles`, `attendance`, `notifications`).
- Columns: `snake_case`; timestamps `*_at` (`timestamptz`, UTC); booleans `is_*`.
- PKs: `uuid` (`gen_random_uuid()`), column `id`.
- FKs: `<referenced_singular>_id` (`teacher_id`, `school_id`).
- Audit columns: `created_at`, `updated_at` on mutable tables.
- Soft delete: `is_active`/`deleted_at` where applicable (see §7.9).

### 7.2 Enums

Business enums are implemented as `text` columns with `CHECK` constraints rather than native PG enums, to allow additive evolution without `ALTER TYPE` migrations:

- `profiles.role ∈ {teacher, admin}`
- `attendance.status ∈ {present, late, checked_out, auto_checkout}`
- `attendance.processing_status ∈ {valid, failed_location}`
- `notifications.type ∈ {attendance_success, late_attendance, outside_radius, checkout_reminder, auto_checkout, system_announcement}`
- `leave_requests.status ∈ {pending, approved, rejected}`

### 7.3 ERD

```mermaid
erDiagram
    schools ||--o{ profiles : has
    schools ||--o{ holidays : has
    profiles ||--o{ attendance : records
    profiles ||--o{ notifications : receives
    profiles ||--o{ leave_requests : requests
    attendance ||--o{ notifications : "relates to"

    schools {
        uuid id PK
        text name
        double latitude
        double longitude
        int allowed_radius_m
        text timezone
        time checkin_start
        time ontime_threshold
        time checkout_start
        timestamptz created_at
        timestamptz updated_at
    }
    profiles {
        uuid id PK_FK
        uuid school_id FK
        text role
        text full_name
        text nip
        text phone
        text email
        text position
        text avatar_url
        bool is_active
        timestamptz created_at
        timestamptz updated_at
    }
    attendance {
        uuid id PK
        uuid teacher_id FK
        uuid school_id FK
        date attendance_date
        timestamptz check_in_at
        timestamptz check_out_at
        text status
        bool is_late
        text processing_status
        double check_in_lat
        double check_in_lng
        double check_out_lat
        double check_out_lng
        int distance_m
        text check_in_photo_url
        text check_out_photo_url
        int working_duration_min
        timestamptz created_at
        timestamptz updated_at
    }
    notifications {
        uuid id PK
        uuid user_id FK
        text type
        text title
        text body
        uuid related_attendance_id FK
        bool is_read
        timestamptz created_at
    }
    holidays {
        uuid id PK
        uuid school_id FK
        date holiday_date
        text description
        timestamptz created_at
    }
    leave_requests {
        uuid id PK
        uuid teacher_id FK
        text type
        date start_date
        date end_date
        text reason
        text status
        uuid reviewed_by FK
        timestamptz created_at
    }
```

### 7.4 Tables, Keys, Constraints

The authoritative DDL (below) encodes all relationships, the critical `UNIQUE (teacher_id, attendance_date)` (duplicate/daily-limit rule), and `CHECK` constraints for enums.

```sql
create table public.schools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  address text,
  latitude double precision not null,
  longitude double precision not null,
  allowed_radius_m integer not null default 1000,
  timezone text not null default 'Asia/Jakarta',
  checkin_start time not null default '06:00',
  ontime_threshold time not null default '07:15',
  checkout_start time not null default '16:00',
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  school_id uuid not null references public.schools(id),
  role text not null default 'teacher' check (role in ('teacher','admin')),
  full_name text not null,
  nip text unique,
  phone text,
  email text not null,
  position text,
  avatar_url text,
  is_active boolean default true,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
create index idx_profiles_school on public.profiles(school_id);
create index idx_profiles_role on public.profiles(role);

create table public.attendance (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  school_id uuid not null references public.schools(id),
  attendance_date date not null,
  check_in_at timestamptz,
  check_out_at timestamptz,
  status text not null default 'present'
    check (status in ('present','late','checked_out','auto_checkout')),
  is_late boolean default false,
  processing_status text not null default 'valid'
    check (processing_status in ('valid','failed_location')),
  check_in_lat double precision,
  check_in_lng double precision,
  check_out_lat double precision,
  check_out_lng double precision,
  distance_m integer,
  check_in_photo_url text,
  check_out_photo_url text,
  working_duration_min integer,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  constraint uq_attendance_teacher_date unique (teacher_id, attendance_date)
);
create index idx_attendance_date on public.attendance(attendance_date);
create index idx_attendance_school_date on public.attendance(school_id, attendance_date);
create index idx_attendance_status on public.attendance(status);
create index idx_attendance_teacher on public.attendance(teacher_id);

create table public.notifications (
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
create index idx_notifications_user_read on public.notifications(user_id, is_read);

create table public.holidays (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id),
  holiday_date date not null,
  description text,
  created_at timestamptz default now(),
  constraint uq_holidays_school_date unique (school_id, holiday_date)
);

create table public.leave_requests (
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
```

### 7.5 Generated Columns

`working_duration_min` could be a generated column, but because it depends on both `check_in_at` and `check_out_at` (the latter set later, sometimes by the scheduler), it is computed in a trigger on check-out rather than as a `GENERATED ALWAYS` column. This keeps a single write path and avoids null-propagation surprises. `attendance_date` is written explicitly at check-in using the school timezone (not a generated `date(check_in_at)`), because the "attendance day" must be the school-local calendar day.

### 7.6 Triggers

```sql
-- updated_at maintenance
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;

create trigger trg_profiles_updated before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger trg_attendance_updated before update on public.attendance
  for each row execute function public.set_updated_at();
create trigger trg_schools_updated before update on public.schools
  for each row execute function public.set_updated_at();

-- authoritative status derivation on check-in insert
create or replace function public.derive_attendance_status()
returns trigger language plpgsql as $$
declare
  s public.schools%rowtype;
  local_ci time;
begin
  select * into s from public.schools where id = new.school_id;
  -- processing_status from distance
  if new.distance_m is not null and new.distance_m > s.allowed_radius_m then
    new.processing_status := 'failed_location';
  else
    new.processing_status := 'valid';
  end if;
  -- late/on-time from server time in school tz (only at check-in)
  if new.check_in_at is not null and new.status in ('present','late') then
    local_ci := (new.check_in_at at time zone s.timezone)::time;
    if local_ci > s.ontime_threshold then
      new.status := 'late'; new.is_late := true;
    else
      new.status := 'present'; new.is_late := false;
    end if;
  end if;
  return new;
end; $$;

create trigger trg_attendance_derive
  before insert on public.attendance
  for each row execute function public.derive_attendance_status();

-- working duration on check-out
create or replace function public.compute_working_duration()
returns trigger language plpgsql as $$
begin
  if new.check_out_at is not null and new.check_in_at is not null then
    new.working_duration_min :=
      floor(extract(epoch from (new.check_out_at - new.check_in_at)) / 60)::int;
  end if;
  return new;
end; $$;

create trigger trg_attendance_duration
  before update on public.attendance
  for each row execute function public.compute_working_duration();
```

### 7.7 Views

An admin recap view precomputes daily join fields for fast reads:

```sql
create or replace view public.v_attendance_admin as
select a.*, p.full_name, p.nip, p.position, p.avatar_url
from public.attendance a
join public.profiles p on p.id = a.teacher_id;
```

Views inherit RLS from base tables, so school isolation still applies.

### 7.8 Materialized Views

For monthly statistics at scale, an optional materialized view aggregates per-teacher monthly counts, refreshed nightly by `pg_cron`:

```sql
create materialized view if not exists public.mv_monthly_stats as
select school_id, teacher_id,
       date_trunc('month', attendance_date)::date as month,
       count(*) filter (where status in ('present','checked_out') and not is_late) as present_cnt,
       count(*) filter (where is_late) as late_cnt,
       count(*) filter (where status='auto_checkout') as auto_cnt,
       count(*) filter (where processing_status='failed_location') as failed_loc_cnt
from public.attendance
group by school_id, teacher_id, date_trunc('month', attendance_date);
```

MVP may compute these on the fly; the materialized view is the scale path.

### 7.9 Soft Delete Strategy

Attendance is **append/update-only and never hard-deleted** (audit integrity). Profiles use `is_active=false` to deactivate rather than delete, preserving historical attendance FKs. Where full soft delete is warranted later, add `deleted_at timestamptz` and filter it in RLS/`WHERE`. Hard deletes cascade only via `auth.users` removal (account deletion), which is an administrative, audited action.

### 7.10 Constraint Rationale

- `UNIQUE (teacher_id, attendance_date)` is the single most important business constraint: it makes "one check-in per teacher per day" a database invariant, so duplicate prevention cannot be bypassed by a race, a retry, or a rogue client. The check-out path *updates* this row rather than inserting, keeping one row per day.
- `CHECK` constraints on enum-like columns keep data clean without native enum migration pain and document the allowed set inline.
- FKs use `on delete cascade` from `auth.users`→`profiles` (account removal) and `profiles`→`attendance` (teacher removal), while `notifications.related_attendance_id` uses `on delete set null` so history survives even if a linked record is removed.
- `nip` is `UNIQUE` to prevent duplicate teacher identities.

### 7.11 Timezone Handling

All timestamps are `timestamptz` stored in UTC. Every business decision that depends on "what time is it at the school" converts using `at time zone school.timezone`. `attendance_date` is written as the school-local date at check-in, so the daily boundary is the school's midnight, not UTC midnight. This is essential for correctness in Indonesia (WIB/WITA/WIT) and any future multi-region deployment, and it is why the derivation trigger and RPCs read the school's `timezone` column rather than assuming a fixed offset.

### 7.12 Index Strategy Summary

| Index | Serves |
|---|---|
| `uq_attendance_teacher_date` | duplicate prevention + teacher history range scans |
| `idx_attendance_school_date` | admin "today by school" and recap |
| `idx_attendance_status` | status filters |
| `idx_notifications_user_read` | unread badge + feed |
| `idx_profiles_school` / `idx_profiles_role` | admin teacher lists, role checks in policies |

Indexes are chosen to cover the exact hot paths in §16.8; no speculative indexes are added, since each index has write cost.


---

## 8. Supabase Architecture

### 8.1 Component Map

```mermaid
graph LR
    subgraph Client
        C[Flutter supabase_flutter]
    end
    subgraph Supabase
        AUTH[Auth: JWT + refresh]
        PG[(Postgres + RLS)]
        RPC[RPC / DB functions]
        STOR[Storage buckets]
        RT[Realtime]
        EF[Edge Functions]
        CRON[pg_cron]
    end
    C -->|access token| AUTH
    C --> PG
    C --> RPC
    C --> STOR
    C --> RT
    C --> EF
    CRON --> EF
    EF -->|service role| PG
    RT --> PG
```

### 8.2 Auth, JWT, Session, Refresh

- Email/password via Supabase Auth. On sign-in, the client receives an access token (JWT, short-lived) and a refresh token.
- `supabase_flutter` persists and auto-refreshes the session; we additionally mirror the refresh token to the iOS Keychain via `flutter_secure_storage` and disable insecure fallbacks.
- The JWT carries `sub = auth.uid()`, which every RLS policy uses. Role/school are read from `profiles` (not the JWT) so authorization is always fresh and centrally managed.

### 8.3 Authentication Flow

```mermaid
sequenceDiagram
    participant App
    participant Auth as Supabase Auth
    participant PG as Postgres
    App->>Auth: signUp(email,pw,{full_name,school_id})
    Auth->>PG: create auth.users
    PG->>PG: trigger handle_new_user() -> insert profiles(role=teacher)
    Auth-->>App: verification email sent
    App->>Auth: signInWithPassword
    Auth-->>App: access + refresh tokens
    App->>App: store refresh in Keychain
    App->>PG: select profiles where id=auth.uid() (RLS: own row)
    PG-->>App: profile(role, school_id)
    App->>App: route by role
```

```sql
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.profiles (id, email, full_name, school_id, role)
  values (new.id, new.email,
          coalesce(new.raw_user_meta_data->>'full_name',''),
          (new.raw_user_meta_data->>'school_id')::uuid,
          'teacher');
  return new;
end; $$;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
```

### 8.4 Authorization Flow (RLS)

```mermaid
flowchart TD
    Q[Client query] --> J[JWT -> auth.uid]
    J --> POL{RLS policy}
    POL -->|own row| OK[allow]
    POL -->|admin same school| OK
    POL -->|else| DENY[deny]
```

RLS enabled on all user tables; deny-by-default. Core policies:

```sql
alter table public.profiles enable row level security;
alter table public.attendance enable row level security;
alter table public.notifications enable row level security;
alter table public.holidays enable row level security;
alter table public.leave_requests enable row level security;

-- profiles: read own or admin same-school; update own
create policy profiles_select on public.profiles for select using (
  id = auth.uid()
  or exists (select 1 from public.profiles me
             where me.id = auth.uid() and me.role='admin'
               and me.school_id = profiles.school_id)
);
create policy profiles_update on public.profiles for update using (id = auth.uid());

-- attendance: teacher own; admin same-school read
create policy attendance_select on public.attendance for select using (
  teacher_id = auth.uid()
  or exists (select 1 from public.profiles me
             where me.id = auth.uid() and me.role='admin'
               and me.school_id = attendance.school_id)
);
create policy attendance_insert on public.attendance for insert
  with check (teacher_id = auth.uid());
create policy attendance_update on public.attendance for update
  using (teacher_id = auth.uid());

-- notifications: own only (inserts via service role from Edge Functions)
create policy notifications_select on public.notifications for select
  using (user_id = auth.uid());
create policy notifications_update on public.notifications for update
  using (user_id = auth.uid());

-- holidays: readable by same-school members
create policy holidays_select on public.holidays for select using (
  exists (select 1 from public.profiles me
          where me.id = auth.uid() and me.school_id = holidays.school_id)
);
```

### 8.5 Role Management

Roles live in `profiles.role`, seeded by admin provisioning (an admin row is created by a privileged migration/seed, never by client self-service). There are no hardcoded credentials; promoting a teacher to admin is a single-row update performed through a privileged path (SQL/console or a future admin RPC guarded by an `is admin` check).

### 8.6 Storage Buckets

| Bucket | Visibility | Path | Access |
|---|---|---|---|
| `attendance-photos` | private | `{teacher_id}/{yyyy-mm-dd}/{checkin\|checkout}.jpg` | teacher writes own prefix; admins read via signed URLs |
| `avatars` | private | `{user_id}/avatar.jpg` | owner writes; signed URL reads |

Storage RLS restricts writes to a user's own prefix; reads for admins are brokered by a `sign-photo-url` Edge Function that checks the requester is an admin of the same school before returning a signed URL.

### 8.7 Realtime

- `todayAttendanceAdminProvider` subscribes to `attendance` changes filtered by `school_id` and today's date.
- `notificationsProvider` subscribes to `notifications` filtered by `user_id`.
- Subscriptions are always filtered to bound fan-out and respect RLS.

### 8.8 RPC / Database Functions

A transactional `rpc_submit_check_in` (optional but recommended) performs eligibility checks (holiday, duplicate), inserts the row, and returns the derived record atomically, so the client cannot partially write. Similarly `rpc_submit_check_out` validates the 16:00 gate and precondition server-side.

```sql
create or replace function public.rpc_submit_check_in(
  p_lat double precision, p_lng double precision, p_distance int,
  p_photo_url text
) returns public.attendance
language plpgsql security definer as $$
declare
  me public.profiles%rowtype;
  s public.schools%rowtype;
  today date;
  row public.attendance;
begin
  select * into me from public.profiles where id = auth.uid();
  select * into s from public.schools where id = me.school_id;
  today := (now() at time zone s.timezone)::date;

  if exists (select 1 from public.holidays
             where school_id = s.id and holiday_date = today) then
    raise exception 'HOLIDAY';
  end if;
  if (now() at time zone s.timezone)::time < s.checkin_start then
    raise exception 'TOO_EARLY';
  end if;

  insert into public.attendance(
    teacher_id, school_id, attendance_date, check_in_at,
    check_in_lat, check_in_lng, distance_m, check_in_photo_url, status)
  values (me.id, s.id, today, now(),
    p_lat, p_lng, p_distance, p_photo_url, 'present')
  returning * into row; -- trigger derives status/processing_status
  return row;
exception when unique_violation then
  raise exception 'DUPLICATE';
end; $$;
```

### 8.9 Edge Functions & Cron

| Function | Trigger | Auth | Responsibility |
|---|---|---|---|
| `attendance-scheduler` | pg_cron every 15 min | service role | reminders 20:00–04:00; auto check-out at 04:00 |
| `validate-attendance` | client RPC (optional) | service role | server re-validation of geofence/time |
| `broadcast-announcement` | admin RPC | service role + admin check | insert `system_announcement` |
| `sign-photo-url` | client RPC | service role + admin check | signed URLs for evidence |

```sql
-- schedule the scheduler (runs frequently; function decides what to do per school tz)
select cron.schedule('attendance-scheduler', '*/15 * * * *',
  $$ select net.http_post(
       url := 'https://<project>.functions.supabase.co/attendance-scheduler',
       headers := '{"Authorization":"Bearer <service_role>"}') $$);
```

---
### 8.10 Migration Ordering

Migrations are ordered and forward-only. Applying them in sequence yields a fully-functional backend.

```
supabase/migrations/
├── 0001_schools.sql                 # schools + updated_at trigger
├── 0002_profiles.sql                # profiles + FK to auth.users + indexes
├── 0003_attendance.sql              # attendance + unique index + indexes
├── 0004_notifications.sql           # notifications + indexes
├── 0005_holidays.sql                # holidays + unique
├── 0006_leave_requests.sql          # future-ready table
├── 0007_triggers.sql                # derive_attendance_status, compute_working_duration
├── 0008_handle_new_user.sql         # auth.users -> profiles bootstrap
├── 0009_rls_enable.sql              # enable RLS on all user tables
├── 0010_rls_policies.sql            # all policies (profiles/attendance/notifications/holidays)
├── 0011_rpc_checkin_checkout.sql    # rpc_submit_check_in / rpc_submit_check_out
├── 0012_views.sql                   # v_attendance_admin
├── 0013_mviews.sql                  # mv_monthly_stats (optional)
├── 0014_storage_buckets.sql         # buckets + storage policies
└── 0015_cron.sql                    # pg_cron schedule for scheduler
```

**Idempotency guard for policies** (avoids `policy already exists` on re-run):

```sql
drop policy if exists attendance_select on public.attendance;
create policy attendance_select on public.attendance for select using (...);
```

Every policy migration uses `drop policy if exists` before `create policy`, so re-running a migration during development does not error.

### 8.11 Storage Bucket & Policy Migration

```sql
insert into storage.buckets (id, name, public)
values ('attendance-photos','attendance-photos', false)
on conflict (id) do nothing;
insert into storage.buckets (id, name, public)
values ('avatars','avatars', false)
on conflict (id) do nothing;

-- teachers write only under their own {teacher_id}/ prefix
create policy "att_photos_insert_own" on storage.objects for insert
  with check (
    bucket_id = 'attendance-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
create policy "att_photos_read_own_or_admin" on storage.objects for select
  using (
    bucket_id = 'attendance-photos'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (select 1 from public.profiles me
                 where me.id = auth.uid() and me.role = 'admin')
    )
  );
```

### 8.12 Client Bootstrap Sequence

```dart
// bootstrap.dart
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  _registerHiveAdapters();
  final env = Env.fromDartDefine();
  await Supabase.initialize(url: env.supabaseUrl, anonKey: env.supabaseAnonKey);

  FlutterError.onError = (d) => AppLogger.error('flutter', d.exception, d.stack);
  runZonedGuarded(
    () => runApp(ProviderScope(
      overrides: [envProvider.overrideWithValue(env)],
      observers: [AppProviderObserver()],
      child: const GoAttendanceApp(),
    )),
    (e, st) => AppLogger.error('zone', e, st),
  );
}
```


## 9. Attendance Engine

The attendance engine is the app's core. Its cardinal rule: **the client proposes, the server disposes.** The client gathers evidence and offers advisory values; PostgreSQL (trigger + optional RPC) decides the persisted status.

### 9.1 Check-In Algorithm

```mermaid
flowchart TD
    A[Tap Check In] --> B{location permission?}
    B -- no --> B1[explain + open settings] --> Z[abort]
    B -- yes --> C[get position stream]
    C --> D[compute distance = Haversine(device, school)]
    D --> E{server time >= 06:00 (school tz)?}
    E -- no --> E1[block: too early] --> Z
    E -- yes --> F{holiday today?}
    F -- yes --> F1[block: holiday] --> Z
    F -- no --> G[Face Verification]
    G --> H{face ok?}
    H -- no --> H1[guidance + retry] --> G
    H -- yes --> I[capture + upload photo]
    I --> J{upload ok?}
    J -- no --> J1[retry / abort - evidence required] --> Z
    J -- yes --> K[rpc_submit_check_in(lat,lng,distance,photo)]
    K --> L{unique violation?}
    L -- yes --> L1[block: duplicate today] --> Z
    L -- no --> M[server trigger derives status + processing_status]
    M --> N[return row -> update cache -> notify]
    N --> O[Success screen]
```

Server derivation (authoritative):
- `processing_status = distance_m <= 1000 ? valid : failed_location` (legacy; new rows never carry `failed_location` because the RPC rejects out-of-range attempts).
- `status = local_time(check_in_at) <= ontime_threshold ? present : late`; `is_late` set accordingly.
- Out-of-range is rejected by the RPC with `OUT_OF_RANGE`; no row is created and no `outside_radius` notification is emitted for the new behaviour (per PRD §6.3 FR-CI-5).

### 9.2 Check-Out Algorithm

```mermaid
flowchart TD
    A[Tap Check Out] --> B{server time >= 16:00?}
    B -- no --> B1[button disabled: available 16:00] --> Z[stop]
    B -- yes --> C{same-day check-in exists?}
    C -- no --> C1[block: no check-in] --> Z
    C -- yes --> D[Face Verification]
    D --> E{face ok?}
    E -- no --> E1[retry] --> D
    E -- yes --> F[capture + upload photo]
    F --> G[update attendance: check_out_at, coords, photo, status=checked_out]
    G --> H[trigger computes working_duration_min]
    H --> I[update cache + notify + show duration]
```

### 9.3 GPS Validation & Radius Calculation

Distance uses the Haversine formula with Earth radius R = 6,371,000 m:

```
a = sin²(Δφ/2) + cos φ1 · cos φ2 · sin²(Δλ/2)
c = 2 · atan2(√a, √(1−a))
distance_m = R · c
valid ⇔ distance_m ≤ 1000 m
```

The client computes this for live UI feedback (green/amber, meter readout) and blocks check-in before face verification when distance > 1000m with "Anda berada di luar jangkauan, mohon coba lagi". The server independently rejects `rpc_submit_check_in` with `OUT_OF_RANGE`, so a spoofed client cannot create an attendance row outside the radius. `geolocator`'s mocked-location flag, when available, is captured and out-of-policy attempts are rejected.

### 9.4 Late Detection

Late is a pure function of the server-side check-in time in the school timezone versus `ontime_threshold` (default 07:15). It is computed in the `derive_attendance_status` trigger, never trusted from the client. Result: `status ∈ {present, late}`, `is_late ∈ {false, true}`.

### 9.5 Working Duration

`working_duration_min = floor((check_out_at − check_in_at) / 60s)`, computed in `compute_working_duration` on any update that sets `check_out_at` — covering both manual and auto check-out uniformly.

### 9.6 Auto Check-Out

```mermaid
sequenceDiagram
    participant CRON as pg_cron (*/15)
    participant EF as attendance-scheduler
    participant PG as Postgres
    CRON->>EF: invoke
    loop each school (in its tz)
        EF->>PG: find open rows (checked in, not out)
        alt 20:00 <= now < 04:00
            EF->>PG: insert checkout_reminder (deduped per day)
        end
        alt now crosses 04:00
            EF->>PG: set check_out_at=04:00, status=auto_checkout
            PG->>PG: trigger computes duration
            EF->>PG: insert auto_checkout notification
        end
    end
```

Idempotency: reminders are deduped by `(user_id, type, attendance_date)` for the current cycle; auto check-out only affects rows still open, so re-invocation is safe.

### 9.7 Duplicate Prevention & Daily Limit

Enforced by `UNIQUE (teacher_id, attendance_date)`. The client also guards the UI, but the DB is the true gate: a duplicate insert raises `unique_violation`, surfaced to the user as "already checked in today."

### 9.8 Time Validation

All windows (06:00, 07:15, 16:00, 20:00, 04:00) are stored per school and evaluated in the school timezone. The lower/upper bounds for check-in and the 16:00 check-out gate are validated both client-side (disable) and server-side (`rpc_submit_check_in` / update guard). Server time (`now()`) is the sole authority.

### 9.9 Attendance Status Calculation (summary)

```mermaid
stateDiagram-v2
    [*] --> present: check-in <= 07:15, valid
    [*] --> late: check-in > 07:15, valid
    present --> checked_out: check-out >= 16:00
    late --> checked_out: check-out >= 16:00
    present --> auto_checkout: 04:00 open
    late --> auto_checkout: 04:00 open
    note right of present
      processing_status set independently:
      in-range=valid, out-range=failed_location
    end note
```

### 9.10 Failure Handling & Recovery

- **Permission denied** (location/camera): abort with explainer + Settings deep link; nothing written.
- **Upload failure**: retry with backoff; if unrecoverable, abort (evidence mandatory) — no partial row.
- **Network loss mid-submit**: the write is atomic via RPC; either it committed (client re-reads today's row on reconnect) or it did not (safe retry). No duplicate due to the unique index.
- **App killed mid-flow**: no row until the atomic submit; resume cleanly from Home.
- **Clock/location spoofing**: server re-derivation nullifies client manipulation; mocked-location flagged.
- **Recovery**: on reconnect, `todayAttendanceProvider` re-reads authoritative state; UI reconciles.

### 9.11 Reference Repository Implementation (Dart)

```dart
class AttendanceRepositoryImpl implements AttendanceRepository {
  final AttendanceRemoteDataSource remote;
  final AttendanceLocalDataSource local;
  final LocationService location;
  final FaceService face;
  final StorageService storage;
  final ConnectivityController connectivity;

  const AttendanceRepositoryImpl({...});

  @override
  Future<Either<Failure, Attendance>> submitCheckIn(CheckInInput input) async {
    if (!connectivity.isOnline) {
      return const Left(NetworkFailure('You are offline. Connect to check in.'));
    }
    try {
      // input.photoUrl already uploaded by the controller after face verify
      final model = await remote.submitCheckIn(
        lat: input.point.lat, lng: input.point.lng,
        distanceM: input.distanceM, photoUrl: input.photoUrl,
      );
      final entity = model.toEntity();
      await local.putToday(model);           // write-through cache
      return Right(entity);
    } on PostgrestException catch (e) {
      return Left(_mapPostgrest(e));          // DUPLICATE/TOO_EARLY/HOLIDAY -> ValidationFailure
    } on StorageException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(UnknownFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Attendance?>> getTodayStatus() async {
    // 1) emit cache fast, 2) refresh if online
    final cached = local.getToday()?.toEntity();
    if (!connectivity.isOnline) return Right(cached);
    try {
      final model = await remote.getToday();
      if (model != null) await local.putToday(model);
      return Right(model?.toEntity() ?? cached);
    } catch (_) {
      return Right(cached); // graceful degradation to cache
    }
  }

  Failure _mapPostgrest(PostgrestException e) {
    final msg = e.message;
    if (msg.contains('DUPLICATE') || e.code == '23505') {
      return const ValidationFailure('You have already checked in today.', ValidationReason.duplicate);
    }
    if (msg.contains('TOO_EARLY')) {
      return const ValidationFailure('Check-in opens at 06:00.', ValidationReason.tooEarly);
    }
    if (msg.contains('HOLIDAY')) {
      return const ValidationFailure('Today is a holiday.', ValidationReason.holiday);
    }
    return ServerFailure(msg);
  }
}
```

### 9.12 Reference Remote DataSource (Dart)

```dart
class AttendanceRemoteDataSource {
  final SupabaseService sb;
  const AttendanceRemoteDataSource(this.sb);

  Future<AttendanceModel> submitCheckIn({
    required double lat, required double lng,
    required int distanceM, required String photoUrl,
  }) async {
    final data = await sb.client.rpc('rpc_submit_check_in', params: {
      'p_lat': lat, 'p_lng': lng, 'p_distance': distanceM, 'p_photo_url': photoUrl,
    });
    return AttendanceModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<AttendanceModel?> getToday() async {
    final today = DateTime.now(); // server re-checks; this is a read filter
    final rows = await sb.client.from('attendance')
        .select().eq('teacher_id', sb.client.auth.currentUser!.id)
        .gte('attendance_date', _schoolLocalDateString(today))
        .limit(1);
    return rows.isEmpty ? null : AttendanceModel.fromJson(rows.first);
  }

  Future<AttendanceModel> submitCheckOut({
    required String id, required double lat, required double lng, required String photoUrl,
  }) async {
    final data = await sb.client.from('attendance').update({
      'check_out_at': DateTime.now().toUtc().toIso8601String(),
      'check_out_lat': lat, 'check_out_lng': lng,
      'check_out_photo_url': photoUrl, 'status': 'checked_out',
    }).eq('id', id).select().single();
    return AttendanceModel.fromJson(data);
  }
}
```

### 9.13 Check-Out Server Guard

The 16:00 gate and the "check-in must exist" precondition are also enforced server-side via a `rpc_submit_check_out` (recommended) that raises `TOO_EARLY_CHECKOUT` / `NO_CHECKIN`:

```sql
create or replace function public.rpc_submit_check_out(
  p_id uuid, p_lat double precision, p_lng double precision, p_photo_url text
) returns public.attendance language plpgsql security definer as $$
declare s public.schools%rowtype; a public.attendance%rowtype; row public.attendance;
begin
  select a2.* into a from public.attendance a2 where a2.id = p_id and a2.teacher_id = auth.uid();
  if a.id is null then raise exception 'NO_CHECKIN'; end if;
  select * into s from public.schools where id = a.school_id;
  if (now() at time zone s.timezone)::time < s.checkout_start then
    raise exception 'TOO_EARLY_CHECKOUT';
  end if;
  update public.attendance set
    check_out_at = now(), check_out_lat = p_lat, check_out_lng = p_lng,
    check_out_photo_url = p_photo_url, status = 'checked_out'
  where id = p_id returning * into row; -- trigger computes duration
  return row;
end; $$;
```


---

## 10. Face Verification

### 10.1 Camera & Permission Flow

```mermaid
flowchart TD
    A[Enter Face screen] --> B{camera permission?}
    B -- denied --> C[explain + open settings] --> Z[abort attendance]
    B -- granted --> D[init front camera stream]
    D --> E[feed frames to ML Kit]
    E --> F{exactly one face?}
    F -- no --> F1[guidance: center/single face] --> E
    F -- yes --> G{quality ok? angle/size/light}
    G -- no --> G1[guidance] --> E
    G -- yes --> H[liveness prompt: blink/smile]
    H --> I{gesture confirmed across frames?}
    I -- no --> H
    I -- yes --> J[capture still -> compress JPEG]
    J --> K[return bytes to attendance flow]
```

### 10.2 Face Detection Configuration

`FaceDetectorOptions`: `enableClassification: true` (eye-open/smile probabilities), `enableTracking: true`, `performanceMode: accurate`. Thresholds (tunable constants, not magic numbers):

| Parameter | MVP value |
|---|---|
| Faces required | exactly 1 |
| Min face size (fraction) | 0.15 |
| Yaw/pitch tolerance | ±15° |
| Eye-open probability | ≥ 0.6 |
| Liveness gesture | blink or smile across ≥ 2 frames |

### 10.3 Image Capture & Storage

On a stable, single, live face, capture a still, downscale to ~640px longest edge, compress to JPEG (~70% quality) to keep uploads small. Upload to `attendance-photos/{teacher_id}/{date}/{checkin|checkout}.jpg`. The returned path is attached to the attendance write. Photos are private; admins view via signed URLs.

### 10.4 Future Upgrade Path to Biometric Recognition

The face capability is isolated behind `FaceService` with a narrow contract: `Future<FaceResult> verify()` returning `{passed, imageBytes}`. Swapping detection for identity **recognition** (e.g., an embedding model comparing against an enrolled template) changes only `FaceService` and adds an enrollment table; the attendance schema (a photo URL + a boolean-passed gate) and all upstream code remain unchanged. An enrollment flow and a `face_templates` table are the only additions.

### 10.5 Failure Scenarios & Retry

- No face / multiple faces / poor light / bad angle → inline guidance, stay on screen, no capture.
- Camera init failure → error state with retry; if hardware unavailable, abort attendance.
- Upload failure → retry with backoff; abort if unrecoverable (evidence required).
- User cancel → return to previous screen; no attendance written.

### 10.6 Reference FaceService (Dart)

```dart
class MlKitFaceService implements FaceService {
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true,
      enableTracking: true,
      performanceMode: FaceDetectorMode.accurate,
      minFaceSize: 0.15,
    ),
  );

  @override
  Future<FaceResult> verify() async {
    final controller = CameraController(
      _frontCamera(), ResolutionPreset.medium, enableAudio: false,
    );
    await controller.initialize();
    var blinkSeen = false, stableFrames = 0;
    late Uint8List captured;

    await for (final frame in _imageStream(controller)) {
      final faces = await _detector.processImage(frame.toInputImage());
      if (faces.length != 1) { stableFrames = 0; continue; }
      final f = faces.first;
      if (!_qualityOk(f)) { stableFrames = 0; continue; }
      // liveness: detect a blink across frames
      final leftOpen = f.leftEyeOpenProbability ?? 1;
      final rightOpen = f.rightEyeOpenProbability ?? 1;
      if (leftOpen < 0.3 && rightOpen < 0.3) blinkSeen = true;
      stableFrames++;
      if (blinkSeen && stableFrames >= 2) {
        captured = await _captureStill(controller);
        break;
      }
    }
    await controller.dispose();
    return FaceResult(passed: true, jpegBytes: await _compress(captured));
  }

  bool _qualityOk(Face f) {
    final yaw = (f.headEulerAngleY ?? 0).abs();
    final pitch = (f.headEulerAngleX ?? 0).abs();
    return yaw <= 15 && pitch <= 15;
  }

  @override
  void dispose() => _detector.close();
}
```

### 10.7 Liveness Strategy & Anti-Spoofing (roadmap)

MVP liveness is a challenge-response blink/smile gate that resists a static photo held to the camera. It is not a strong anti-spoofing guarantee (a video replay could pass). The roadmap upgrades this in order: (1) randomized challenge (blink *then* smile) to raise replay cost; (2) on-device passive liveness (texture/depth) if available; (3) face **recognition** with enrolled templates to bind the capture to identity. Because all of this sits behind `FaceService`, none of it touches the attendance schema or engine.

### 10.8 Face Failure Matrix

| Condition | Detection | Response |
|---|---|---|
| No face | `faces.isEmpty` | "Center your face" |
| Multiple faces | `faces.length > 1` | "Only one person in frame" |
| Off-angle | yaw/pitch > 15° | "Look straight at the camera" |
| Too small/far | `minFaceSize` fail | "Move closer" |
| Poor light | low classification confidence | "Find better lighting" |
| No liveness | blink not seen | keep prompting |
| Camera init fail | exception | error + retry; abort if hardware unavailable |


---

## 11. Notification System

### 11.1 Architecture

Two channels: an authoritative **in-app feed** (the `notifications` table, source of truth) and, in a later phase, **push** via APNs. In MVP, server events insert rows (via Edge Functions/RPC); the client renders them in realtime and displays local notifications for foreground/near-real-time cues.

```mermaid
graph LR
    subgraph Server
        SCHED[attendance-scheduler]
        RPCI[rpc_submit_check_in]
        BROAD[broadcast-announcement]
    end
    NT[(notifications table)]
    SCHED --> NT
    RPCI --> NT
    BROAD --> NT
    NT -->|Realtime user_id| APP[Flutter notificationsProvider]
    APP --> LOCAL[flutter_local_notifications]
    APP --> BADGE[unreadCountProvider]
```

### 11.2 Reminder Scheduler, Edge Functions, Cron

`pg_cron` invokes `attendance-scheduler` every 15 minutes. The function evaluates each school in its own timezone: between 20:00 and 04:00 it inserts `checkout_reminder` rows for open records (deduped per cycle), and at the 04:00 boundary it performs auto check-out plus an `auto_checkout` notification. Because scheduling authority is server-side, reminders and closures fire regardless of whether the app is open.

### 11.3 Notification Content Rules

| Type | Trigger | Deep link |
|---|---|---|
| `attendance_success` | valid check-in | attendance detail |
| `late_attendance` | check-in > 07:15 | attendance detail |
| `outside_radius` | out-of-range attempt | attendance detail |
| `checkout_reminder` | 20:00→04:00 / 15 min | check-out |
| `auto_checkout` | 04:00 closure | attendance detail |
| `system_announcement` | admin broadcast | announcement |

### 11.4 Push Notification Flow (future phase)

```mermaid
sequenceDiagram
    participant EF as Edge Function
    participant APNs
    participant iOS
    EF->>APNs: push payload {title, body, route}
    APNs->>iOS: deliver
    iOS->>App: tap -> route via GoRouter
```

Device APNs tokens will be stored in a `device_tokens` table; the scheduler will additionally call APNs. MVP delivers via in-app realtime + local notifications.

### 11.5 History, Read Status, Retry

- Feed is paginated, newest first; unread bolded; `is_read` toggled on tap; `markAllRead` bulk-updates.
- Insert retries: Edge Functions use idempotent dedupe keys so a retried cron run does not duplicate.
- Client realtime reconnects automatically; on reconnect it refetches the latest page to fill any gap.

### 11.8 Client Notification Handling

```dart
class NotificationsController extends StreamNotifier<List<NotificationItem>> {
  @override
  Stream<List<NotificationItem>> build() {
    final sb = ref.watch(supabaseServiceProvider);
    final uid = sb.client.auth.currentUser!.id;
    return sb.client
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', uid)            // server-side filter honoring RLS
      .order('created_at')
      .map((rows) => rows.map(NotificationModel.fromJson).map((m) => m.toEntity()).toList())
      .map(_showNewLocally);         // side-effect: local notification for fresh inserts
  }
}
final unreadCountProvider = Provider<int>((ref) =>
  ref.watch(notificationsProvider).maybeWhen(
    data: (list) => list.where((n) => !n.isRead).length, orElse: () => 0));
```

New inserts arriving via realtime trigger a local notification (foreground/near-real-time), while the table remains the durable record. Tapping a local notification carries a `route` payload consumed by the router. Marking read is an optimistic update: the row flips locally, the server update follows, and a failure rolls back — keeping the badge responsive.

### 11.9 Notification Delivery Guarantees

The in-app feed guarantees eventual delivery: because rows are written server-side and streamed with an RLS-filtered subscription, a user who was offline sees all missed notifications on reconnect (the stream replays current state). Local and (phase-2) push notifications are best-effort nudges layered on top; losing one never loses the underlying record. This separation — durable feed vs. best-effort nudge — is deliberate and mirrors the attendance engine's "persist then notify" ordering.


### 11.6 Reference Edge Function: `attendance-scheduler` (Deno/TypeScript)

```ts
// supabase/functions/attendance-scheduler/index.ts
import { createClient } from "jsr:@supabase/supabase-js";

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, // server-only
);

function localParts(tz: string, now = new Date()) {
  const fmt = new Intl.DateTimeFormat("en-CA", {
    timeZone: tz, hour12: false,
    year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", minute: "2-digit",
  });
  const p = Object.fromEntries(fmt.formatToParts(now).map(x => [x.type, x.value]));
  return { date: `${p.year}-${p.month}-${p.day}`, hh: +p.hour, mm: +p.minute };
}

Deno.serve(async () => {
  const { data: schools } = await supabase.from("schools").select("*");
  for (const s of schools ?? []) {
    const { date, hh } = localParts(s.timezone);
    // "attendance day" key handles the overnight 20:00->04:00 window
    const inReminderWindow = hh >= 20 || hh < 4;

    // fetch open records for this school
    const { data: open } = await supabase
      .from("attendance").select("*")
      .eq("school_id", s.id)
      .not("check_in_at", "is", null)
      .is("check_out_at", null)
      .in("status", ["present", "late"]);

    for (const row of open ?? []) {
      if (inReminderWindow) {
        // dedupe: one reminder per user per attendance_date per 15-min tick
        await supabase.from("notifications").insert({
          user_id: row.teacher_id,
          type: "checkout_reminder",
          title: "Don't forget to check out",
          body: "You haven't checked out yet. Tap to check out.",
          related_attendance_id: row.id,
        });
      }
      if (hh === 4) { // 04:00 boundary -> auto check-out
        const checkoutAt = new Date(); // server; trigger computes duration
        await supabase.from("attendance").update({
          check_out_at: checkoutAt.toISOString(),
          status: "auto_checkout",
        }).eq("id", row.id);
        await supabase.from("notifications").insert({
          user_id: row.teacher_id,
          type: "auto_checkout",
          title: "Auto check-out applied",
          body: "You were automatically checked out at 04:00.",
          related_attendance_id: row.id,
        });
      }
    }
  }
  return new Response(JSON.stringify({ ok: true }), {
    headers: { "content-type": "application/json" },
  });
});
```

Idempotency note: production hardening adds a `reminder_log(user_id, attendance_date, sent_at)` or a `last_reminder_at` column checked before insert, so a retried cron tick cannot double-send. Auto check-out is naturally idempotent because it only matches still-open rows.

### 11.7 Reference Edge Function: `broadcast-announcement`

```ts
// admin-only broadcast to all teachers in the admin's school
Deno.serve(async (req) => {
  const { title, body } = await req.json();
  const jwt = req.headers.get("Authorization")?.replace("Bearer ", "");
  const caller = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: `Bearer ${jwt}` } },
  });
  const { data: me } = await caller.from("profiles").select("role, school_id").single();
  if (me?.role !== "admin") return new Response("forbidden", { status: 403 });

  const { data: teachers } = await supabase.from("profiles")
    .select("id").eq("school_id", me.school_id).eq("role", "teacher");
  const rows = (teachers ?? []).map(t => ({
    user_id: t.id, type: "system_announcement", title, body,
  }));
  await supabase.from("notifications").insert(rows);
  return new Response(JSON.stringify({ sent: rows.length }));
});
```


---

## 12. Offline Strategy

### 12.1 Philosophy

**Reads are offline-tolerant; writes are online-authoritative in MVP.** Attendance validity depends on server time, geofence, and photo upload, so a check-in cannot be trusted if fabricated offline. Therefore the app caches reads aggressively but gates attendance writes behind connectivity, with a designed (phase-2) durable queue for true offline capture.

### 12.2 Hive Usage

| Box | Contents | Purpose |
|---|---|---|
| `today_box` | today's attendance row | instant Home status |
| `history_box` | recent history pages per range | fast history re-open |
| `profile_box` | current profile | instant Profile/Home |
| `settings_box` | app preferences | persisted settings |
| `pending_box` (phase 2) | queued attendance attempts | offline capture |

Boxes are typed via Hive adapters generated for cache DTOs (never domain entities directly, to keep serialization out of domain).

### 12.3 Synchronization

Repositories are write-through on read: a successful remote fetch updates the corresponding Hive box. On screen load, the repository returns cached data immediately (marked stale) then refreshes from remote and emits the fresh value. Realtime data bypasses cache for liveness.

```mermaid
flowchart LR
    UI[Screen] --> R[Repository]
    R --> H{cache hit?}
    H -- yes --> UI2[emit cached - stale] 
    R --> N{online?}
    N -- yes --> RemoteFetch[fetch remote] --> Wcache[write-through Hive] --> UI3[emit fresh]
    N -- no --> Banner[offline banner]
```

### 12.4 Offline Queue & Pending Attendance (phase 2 design)

When enabled, an offline check-in captures location + photo locally, enqueues a `pending_box` entry with a client-generated idempotency key, and shows a "pending sync" status. On reconnect, a background sync drains the queue by calling `rpc_submit_check_in` with the captured timestamp; the server still validates geofence and derives status. Because the unique index is `(teacher_id, attendance_date)`, at most one row per day survives, and the idempotency key prevents double submission.

### 12.5 Conflict Resolution

- **Duplicate day**: server unique index wins; the queued item is reconciled to the existing row.
- **Late arrival of a stale write**: server derives status from the captured `check_in_at`; if a valid row already exists, the queued attempt is discarded with a logged reason.
- **Last-write-wins** only for non-authoritative fields (e.g., a later profile edit); attendance authority always rests server-side.

### 12.6 Background Sync & Recovery

A connectivity listener triggers a drain on reconnect; a periodic background task (where iOS permits) retries. After any reconnect, `todayAttendanceProvider` and active history providers invalidate to reconcile with authoritative state.

### 12.7 Pending Queue Schema (phase 2)

```dart
@HiveType(typeId: 20)
class PendingCheckIn {
  @HiveField(0) final String idempotencyKey; // client uuid
  @HiveField(1) final double lat;
  @HiveField(2) final double lng;
  @HiveField(3) final int distanceM;
  @HiveField(4) final DateTime capturedAt;   // used as authoritative check_in_at
  @HiveField(5) final String localPhotoPath; // uploaded on drain
  @HiveField(6) int attempts;
}
```

### 12.8 Sync Algorithm (phase 2)

```mermaid
flowchart TD
    A[connectivity -> online] --> B[read pending_box]
    B --> C{empty?}
    C -- yes --> DONE[stop]
    C -- no --> D[take next item]
    D --> E[upload localPhoto -> photoUrl]
    E --> F[rpc_submit_check_in with capturedAt + idempotencyKey]
    F --> G{result}
    G -- ok --> H[remove item; update today cache]
    G -- DUPLICATE --> I[reconcile to existing row; remove item]
    G -- transient error --> J[attempts++; keep; backoff]
    H --> C
    I --> C
    J --> C
```

The server accepts a client `check_in_at` for queued items but still derives status from *that* timestamp and recomputes geofence validity from `distance_m`. Idempotency keys plus the daily unique index guarantee at-most-once effect even if the drain runs twice. This design is documented now so the schema and RPC signatures are forward-compatible; it is gated behind a feature flag and off in MVP.

### 12.9 What Is NOT Cached

Realtime feeds (admin today, notifications) are never served from cache as authoritative — they always reflect live server state, falling back only to a "last seen" read-only snapshot with a staleness banner if offline. Attendance *writes* are never queued in MVP.


---

## 13. Security Design

### 13.1 Authentication

Supabase Auth (email/password) with mandatory email verification and an enforced password policy (min 8, strength hints). Sessions are JWT-based with short-lived access tokens and rotating refresh tokens. The client never stores passwords; only the refresh token is persisted, in the Keychain.

### 13.2 Authorization

Authorization is entirely RLS-driven and derived from `profiles.role` and `school_id`. There are no client-trusted roles: even if a malicious client claims admin, RLS denies cross-tenant reads because policies re-check the requester's `profiles` row. Admin write scope is limited (MVP: own profile only).

### 13.3 Secure Storage

Refresh tokens and any sensitive local flags live in `flutter_secure_storage` (iOS Keychain, `first_unlock_this_device` accessibility). No tokens in `SharedPreferences`/Hive. Hive holds only non-sensitive cached domain data.

### 13.4 Token Refresh

`supabase_flutter` auto-refreshes access tokens using the refresh token. On refresh failure (revoked/expired), the app clears the session and secure storage and routes to `/login` without data loss. A single-flight guard prevents concurrent refresh storms.

### 13.5 Data Encryption

- **In transit:** TLS everywhere (Supabase default).
- **At rest (server):** managed by Supabase/Postgres.
- **At rest (device):** tokens in Keychain; attendance photos are transient locally and removed after upload; Hive boxes contain no secrets. Optional Hive encryption (`HiveAesCipher` with a Keychain-stored key) can be enabled if cached PII sensitivity increases.

### 13.6 API Security

All data access goes through the Supabase client with the user's JWT; RLS is the authorization boundary. Privileged operations (broadcast, signed URLs, scheduler) run only in Edge Functions with the service-role key, which never ships to the client. RPCs are `security definer` but re-check `auth.uid()`/role internally.

### 13.7 SQL Injection Prevention

The Supabase client uses parameterized queries and PostgREST filters; no string-concatenated SQL on the client. Server functions use parameterized PL/pgSQL. Dynamic SQL is avoided; where unavoidable, `format(%I/%L)` is used.

### 13.8 RLS Policies

See §8.4 for the policy set. Principles: deny-by-default, explicit `select/insert/update` policies, admin visibility scoped to same `school_id`, notifications writable only by service role. Every new table ships with RLS enabled in the same migration.

### 13.9 Permission Handling

Location and camera permissions are requested contextually (at first check-in), with clear rationale and a Settings deep link on denial. The app functions for non-attendance features without these permissions but blocks attendance with an explanation.

### 13.10 Sensitive Data & Secrets Management

- **PII minimization:** store only necessary fields; face images in a private bucket with a retention policy.
- **Secrets:** Supabase URL + anon key injected via `--dart-define` at build; service-role key only in Edge Function environment; nothing sensitive committed. `.env` templates are non-secret; real values come from CI secrets.

```mermaid
flowchart TD
    Dev[Developer] -->|--dart-define| Build[App build: URL + anon key]
    CI[CI secrets] --> Build
    CI --> EFENV[Edge Function env: service role]
    Build -.never contains.-> SR[(service role key)]
```

### 13.11 Threat Model (STRIDE-lite)

| Threat | Vector | Control |
|---|---|---|
| Spoofing identity | stolen token | short-lived JWT; refresh rotation; Keychain storage; sign-out on refresh failure |
| Tampering (status) | client sends fake status | server trigger derivation; client values advisory only |
| Tampering (location) | mock GPS | mock flag capture; server geofence recompute; anomaly logging |
| Repudiation | "I did check in" disputes | append-only records with evidence (coords, photo, timestamps) |
| Information disclosure | cross-tenant read | RLS deny-by-default; CI RLS tests; signed URLs for photos |
| DoS | request flooding | Supabase rate limits; filtered realtime; pagination |
| Elevation of privilege | teacher → admin | role in DB only; promotion via privileged path; RLS re-checks role per query |

### 13.12 Session Lifecycle Security

```mermaid
sequenceDiagram
    participant App
    participant SB as Supabase
    App->>SB: access token (each request)
    Note over App,SB: token near expiry
    App->>SB: refresh(refresh_token)
    alt success
        SB-->>App: new access + rotated refresh
        App->>App: persist rotated refresh (Keychain)
    else revoked/expired
        SB-->>App: 401
        App->>App: clear session + Keychain -> /login
    end
```

Single-flight refresh: concurrent 401s trigger exactly one refresh; other calls await its result to avoid a refresh storm and refresh-token races.

### 13.13 Privacy & Retention

Face images are personal data. They live in a private bucket, are referenced only by path, and are subject to a retention policy (e.g., purge check-in/out photos older than N months via a scheduled function) — configurable per deployment. Only same-school admins can view them, and only through short-lived signed URLs. No image is ever made public.


---

## 14. Error Handling Strategy

### 14.1 Global Error Handler

`bootstrap.dart` runs the app in a guarded zone with `FlutterError.onError` and `PlatformDispatcher.instance.onError` hooks routing uncaught errors to the logger (and future crash reporter). No uncaught exception should crash silently.

### 14.2 Exception & Failure Model

Low-level `AppException`s are caught at the repository boundary and mapped to a sealed `Failure` hierarchy consumed by the UI:

```mermaid
classDiagram
    class Failure
    Failure <|-- NetworkFailure
    Failure <|-- AuthFailure
    Failure <|-- PermissionFailure
    Failure <|-- LocationFailure
    Failure <|-- FaceFailure
    Failure <|-- ValidationFailure
    Failure <|-- ServerFailure
    Failure <|-- CacheFailure
    Failure <|-- UnknownFailure
    ValidationFailure : reason (too_early|duplicate|no_checkin|holiday|out_of_range)
```

```dart
sealed class Failure {
  final String message;
  const Failure(this.message);
}
class NetworkFailure extends Failure { const NetworkFailure(super.m); }
class ValidationFailure extends Failure {
  final ValidationReason reason;
  const ValidationFailure(super.m, this.reason);
}
// ... others
```

Use cases return `Either<Failure, T>` (dartz) or a `Result<T>` sealed type. Presentation maps each failure to a message + action via `async_value_ext.dart`.

### 14.3 Retry Strategy

Transient failures (network, upload) retry with exponential backoff (e.g., 3 attempts, 300ms → 1.2s) inside services; business failures never retry automatically. UI offers manual retry preserving input.

### 14.4 Logging, Crash Recovery, Graceful Degradation

- All failures logged with context (feature, action, non-PII metadata).
- Crash recovery: on next launch, session restores and the user resumes at their role home; no partial attendance persists.
- Graceful degradation: offline → cached reads + banners; permission denied → feature-scoped block with guidance; realtime drop → periodic refetch.

### 14.5 Failure → UI Mapping

| Failure | Message (example) | Action |
|---|---|---|
| `NetworkFailure` | "You're offline." | retry / cached view |
| `PermissionFailure(location)` | "Location permission is required to check in." | Open Settings |
| `PermissionFailure(camera)` | "Camera permission is required for face verification." | Open Settings |
| `LocationFailure(mocked)` | "Mock location detected; attendance can't be validated." | dismiss |
| `FaceFailure` | "Couldn't verify your face. Center a single face in good light." | retry |
| `ValidationFailure(tooEarly)` | "Check-in opens at 06:00." | dismiss |
| `ValidationFailure(duplicate)` | "You've already checked in today." | dismiss |
| `ValidationFailure(noCheckin)` | "Check in first before checking out." | dismiss |
| `ValidationFailure(holiday)` | "Today is a holiday." | dismiss |
| `AuthFailure` | "Invalid email or password." | inline |
| `ServerFailure` | "Something went wrong. Please try again." | retry |

An `async_value_ext.dart` helper centralizes this mapping so screens don't duplicate copy:

```dart
extension AsyncValueUX<T> on AsyncValue<T> {
  Widget render({
    required Widget Function(T) data,
    Widget? loading,
    Widget Function(Failure)? error,
  }) => when(
    data: data,
    loading: () => loading ?? const CenteredSpinner(),
    error: (e, _) => (error ?? _defaultError)(e is Failure ? e : UnknownFailure('$e')),
  );
}
```

### 14.6 Crash & Recovery Guarantees

- No attendance is ever half-written: the atomic RPC either commits a full row or none.
- On relaunch after a crash, session restores and the user lands at their role home; `todayAttendanceProvider` reflects the true server state.
- Uncaught errors are logged in a guarded zone and (future) reported to a crash service; they never leave the app in an inconsistent auth state.


---

## 15. Logging & Monitoring

### 15.1 App Logs

A `Logger` abstraction (wrapping `logger` package) with levels (`debug/info/warn/error`). A Riverpod `ProviderObserver` logs provider lifecycle and errors in debug. No PII in logs; user is referenced by `auth.uid()` only.

### 15.2 Supabase Logs

Edge Function executions log run time, per-school counts of reminders sent and auto check-outs applied. Postgres logs capture RLS denials and constraint violations for audit. Function logs are reviewed for scheduler health.

### 15.3 Analytics Events (design)

A thin `Analytics` interface (no-op in MVP, pluggable later) captures funnel events: `check_in_started`, `check_in_succeeded`, `check_in_failed{reason}`, `check_out_succeeded`, `auto_checkout_applied`, `face_retry`, `gps_out_of_range`. This enables the success metrics in the PRD without committing to a vendor now.

### 15.4 Performance Metrics

Track cold-start time, check-in flow duration, query latencies (via timing wrappers), and frame build times in debug. Targets per PRD NFRs (cold start ≤ 3s, check-in ≤ 20s median).

### 15.5 Attendance Events & Audit Trail

Attendance rows are themselves the audit trail: append/update-only, each carrying evidence (coords, distance, photo, timestamps, derived status). The scheduler's actions (auto check-out) are distinguishable by `status='auto_checkout'`. Notification rows record every user-facing event. Nothing is hard-deleted, so history is reconstructable.

### 15.6 Observability Signals & Alerts

| Signal | Source | Healthy | Alert when |
|---|---|---|---|
| Scheduler run success | Edge Function logs | every 15 min | 2 consecutive misses |
| Auto check-out count | function return | small, expected | spike (schedule bug) |
| RLS denials | Postgres logs | low, expected | sustained rise (client bug/attack) |
| Check-in failure rate | analytics | < 5% | > 15% over 1h |
| GPS out-of-range rate | analytics | low | sudden spike (config/geofence error) |
| Realtime disconnects | client logs | rare | frequent (network/limits) |

### 15.7 Logging Discipline

Log records are structured `{level, feature, action, code, latencyMs}` with **no PII** — never full name, email, coordinates, or photo URLs. Users are referenced by `auth.uid()`. Debug-only verbose logs are stripped from release via log level gating. A `ProviderObserver` records provider add/update/error/dispose in debug to trace state bugs quickly.

### 15.8 Audit Reconstruction

Given the append/update-only tables, any teacher's day is reconstructable from: the attendance row (all evidence + derived status), the notification rows (what the user was told and when), and — for closures — the `auto_checkout` marker plus the scheduler log confirming the run. This satisfies the PRD's dispute-resolution and compliance needs without a separate audit table.


---

## 16. Performance Optimization

### 16.1 Lazy Loading & Pagination

History and admin lists are cursor-paginated (`created_at`/`attendance_date` + id) with infinite scroll. Providers expose `fetchMore()`; pages cached per range. Charts fetch aggregated data, not raw rows.

### 16.2 Caching

Write-through Hive cache for today/profile/history yields instant first paint; realtime keeps admin/notifications live. `keepAlive` is used only for providers worth retaining; others auto-dispose to free memory.

### 16.3 Image Optimization

Face photos are downscaled and compressed before upload (~640px, JPEG ~70%). Admin evidence loads via signed URLs with cached network images and placeholders; avatars are small and cached.

### 16.4 Database & Query Optimization

Indexes on `(school_id, attendance_date)`, `(teacher_id, attendance_date)` (unique), `status`, and `(user_id, is_read)` cover the hot paths (today by school, history by teacher, unread counts). Admin monthly stats use the materialized view at scale. Queries select only needed columns; realtime is filtered server-side.

### 16.5 Riverpod & Widget Optimization

- Prefer `select` to watch minimal slices and avoid rebuilds.
- Use `const` widgets, `ListView.builder`, `RepaintBoundary` for charts, and stable keys.
- Split large screens into small `ConsumerWidget`s so only affected subtrees rebuild.
- Avoid rebuilding the realtime clock's ancestors — isolate the ticking `Text`.

### 16.6 Memory Management

Auto-dispose transient providers; close ML Kit detector and camera controller on screen exit; cancel realtime channels on dispose; bound Hive box sizes (trim old history pages).

### 16.7 Performance Budgets

| Interaction | Budget | Technique |
|---|---|---|
| Cold start → first paint | ≤ 3 s | minimal bootstrap; cached profile/today paint first |
| Home interactive | ≤ 1 s after paint | cache-first reads |
| Check-in flow (tap → confirm) | ≤ 20 s median | parallelize where safe; compress photo; single RPC |
| History page load | ≤ 800 ms | indexed query + cached first page |
| Admin today feed update | ≤ 1 s | filtered realtime, incremental row updates |
| Frame build | ≤ 16 ms (60fps) | `const`, `select`, `RepaintBoundary`, builders |

### 16.8 Query Cost Notes

- "Today by school" (admin) hits `idx_attendance_school_date` — index-only for the common columns.
- "History by teacher" hits the unique `(teacher_id, attendance_date)` index in range scans.
- Unread badge uses partial index intent via `(user_id, is_read)`.
- Monthly stats read the materialized view at scale rather than scanning raw rows.
- All list endpoints paginate; no unbounded `select *` over large tables.

### 16.9 Realtime Efficiency

Every subscription carries a server-side filter (`school_id`/`user_id` and, for admin today, the current date) so the client receives only relevant change events. On row updates, providers patch the single changed item in place rather than refetching the list, minimizing rebuilds and bandwidth.


---

## 17. Dependency Management

For each package: purpose, reason, alternative, best practice.

| Package | Purpose | Reason | Alternative | Best practice |
|---|---|---|---|---|
| `supabase_flutter` | Auth/DB/Storage/Realtime/RPC | Official, integrated | raw REST | single `SupabaseService` wrapper |
| `flutter_riverpod` (+`riverpod_generator`) | State/DI | Compile-safe, testable | Bloc, Provider | providers per feature; override in tests |
| `go_router` | Navigation | Declarative, redirect guards | auto_route | central router; route constants |
| `hive` / `hive_flutter` | Offline cache | Fast, typed | Isar, Drift | cache DTOs + adapters, not entities |
| `flutter_secure_storage` | Token storage | Keychain-backed | — | store only refresh token/secrets |
| `google_maps_flutter` | Geofence map | Native maps | mapbox | render school circle + user pin |
| `geolocator` | Location/distance | Streams + mock flag | location | request contextually; detect mock |
| `google_mlkit_face_detection` | Face detection | On-device, free | camera+custom ML | close detector on dispose |
| `camera` | Camera stream | ML Kit input | image_picker | dispose controller |
| `fl_chart` | Admin charts | Flexible | syncfusion | wrap in `ChartPanel` |
| `connectivity_plus` | Connectivity | Online/offline gating | internet_connection_checker | drive banners + write gate |
| `flutter_local_notifications` | Local notifications | Foreground cues | awesome_notifications | channel setup on init |
| `dartz` (or custom) | `Either`/`Result` | Typed failures | fpdart | `Either<Failure,T>` in use cases |
| `freezed` + `json_serializable` | Immutable models/DTOs | Boilerplate-free | manual | entities immutable; DTO mappers |
| `intl` / `timezone` | i18n/tz | School-tz correctness | — | evaluate windows in school tz |
| `logger` | Logging | Leveled logs | — | no PII |

Version pinning: use a committed `pubspec.lock`; upgrade deliberately; avoid `any` constraints.

### 17.1 Package Best-Practice Notes

- **supabase_flutter:** initialize once in bootstrap; wrap in `SupabaseService`; never call the raw client from widgets; always filter realtime subscriptions.
- **riverpod:** prefer code-gen for consistency; auto-dispose by default; expose interfaces, override in tests; use `select` to minimize rebuilds.
- **go_router:** drive `redirect` from auth state; keep route strings in `routes.dart`; use `ShellRoute` for role shells.
- **hive:** register adapters at startup; store DTOs not entities; bound box growth; consider `HiveAesCipher` if PII sensitivity rises.
- **geolocator:** request `LocationSettings` with high accuracy only during check-in; check `isMocked`; handle `LocationServiceDisabledException`.
- **google_mlkit_face_detection:** always `close()` the detector; use `accurate` mode; keep thresholds in constants; dispose the camera controller.
- **flutter_local_notifications:** create channels on init; carry a `route` payload; request permission at the right moment.
- **fl_chart:** wrap charts in `RepaintBoundary`; feed pre-aggregated data.
- **dartz/Either:** never `throw` across the domain boundary; map exceptions to `Failure` in repositories.

### 17.2 Dependency Governance

Introduce a new package only when it replaces meaningful custom code or provides a capability the team should not build. Each addition is reviewed for maintenance health, license, platform support (iOS), and binary-size impact. Prefer official/first-party plugins. Removing a dependency is a normal refactor, eased by the infrastructure seam that isolates SDKs in `services/`.


---

## 18. Coding Standards

### 18.1 Naming

- Classes `PascalCase`; files `snake_case.dart`; members `camelCase`; constants `lowerCamelCase` or `SCREAMING_SNAKE` for compile-time top-levels.
- Providers end `Provider`; controllers `Controller`; use cases are verbs (`SubmitCheckIn`); repositories `XRepository`/`XRepositoryImpl`; datasources `XRemoteDataSource`/`XLocalDataSource`; DTOs `XModel`; entities plain nouns (`Attendance`).

### 18.2 Folder & File Conventions

One public class per file (small helpers may co-locate). Feature files live under the correct slice (`data`/`domain`/`presentation`). No cross-feature imports except via domain/shared. Barrel files optional but consistent.

### 18.3 Widget Rules

Widgets are `const` where possible, small, and stateless unless local ephemeral state is needed. No business logic or IO in widgets; they read providers and render. Extract subtrees to reduce rebuilds. Every screen implements loading/empty/success/error states.

### 18.4 Provider Rules

Providers expose interfaces, auto-dispose by default, use `.family` with typed args, and never hold `BuildContext`. Side-effecting intents live in notifiers, not widgets.

### 18.5 Repository & UseCase Rules

Repositories return `Either<Failure, T>`, translate exceptions, and orchestrate datasources. Use cases are single-purpose with one `call(...)`, no framework imports, fully unit-tested including boundaries.

### 18.6 Documentation & Comments

Public classes/methods carry `///` doc comments stating intent and invariants (especially business rules). Comments explain *why*, not *what*. Business-rule constants reference their PRD/TDD rule id.

### 18.7 Imports & Formatting

Ordered imports (dart → package → project), `dart format` enforced, relative imports within a feature, package imports across features. Trailing commas for better diffs.

### 18.8 Lint Rules

`flutter_lints` + curated `analysis_options.yaml`: `prefer_const_constructors`, `always_use_package_imports` (or relative-within-feature convention), `require_trailing_commas`, `avoid_print` (use logger), `unawaited_futures`, `prefer_final_locals`. CI fails on any analyzer issue.

```yaml
# analysis_options.yaml
include: package:flutter_lints/flutter.yaml
analyzer:
  language:
    strict-casts: true
    strict-raw-types: true
  errors:
    invalid_annotation_target: ignore
    unawaited_futures: error
    avoid_print: error
  exclude:
    - "**/*.g.dart"
    - "**/*.freezed.dart"
linter:
  rules:
    prefer_const_constructors: true
    prefer_const_declarations: true
    require_trailing_commas: true
    prefer_final_locals: true
    unnecessary_this: true
    always_declare_return_types: true
    avoid_dynamic_calls: true
    prefer_single_quotes: true
    sort_child_properties_last: true
    use_build_context_synchronously: true
```

### 18.9 Business-Rule Constant Referencing

Every hardcoded time or threshold that mirrors the DB is defined once in `core/constants/time_windows.dart` and documented with its rule id; screens/logic reference the constant, never a literal. The DB remains the source of truth; these constants exist only for UX (client disable/hints) and must match the seeded school defaults.

```dart
/// Default time windows. Server (schools table) is authoritative; these mirror
/// defaults for client-side UX gating only. See TDD §7.4 / PRD §7.1.
abstract final class TimeWindows {
  static const checkinStart = TimeOfDay(hour: 6, minute: 0);   // BR-1
  static const ontime = TimeOfDay(hour: 7, minute: 15);        // BR-2/3
  static const checkoutStart = TimeOfDay(hour: 16, minute: 0); // BR-4
  static const reminderStart = TimeOfDay(hour: 20, minute: 0); // BR-6
  static const autoCheckout = TimeOfDay(hour: 4, minute: 0);   // BR-9
}
```


---

## 19. Testing Strategy

### 19.1 Test Pyramid

```mermaid
graph TD
    U[Unit tests: use cases, mappers, utils, status derivation] --> W[Widget tests: screen states, disabled rules]
    W --> I[Integration tests: check-in/out happy path]
    style U fill:#eefaf0
    style W fill:#eef6ff
    style I fill:#fff7e6
```

### 19.2 Unit Testing

Every use case and pure function is unit-tested, including **boundary times** (05:59/06:00, 07:15/07:16, 15:59/16:00) and **geofence boundaries** (1000m allowed, 1001m rejected). Status-derivation logic is tested against a matrix mirroring the PRD decision tables. Target ≥ 70% coverage overall, ~100% on domain use cases and the attendance engine helpers.

### 19.3 Repository Testing

Repositories tested with fake datasources verifying: correct mapping DTO↔entity, exception→`Failure` translation, cache write-through, and offline gating behavior.

### 19.4 Supabase Mocking

Datasources are tested against a mocked Supabase client (interface seam in `SupabaseService`) or a local Supabase instance in CI. RLS is verified with integration tests using two seeded users (teacher, admin) asserting cross-tenant denial.

### 19.5 Widget Testing

Each screen tested for all four states and for rule-driven UI (check-out disabled < 16:00, duplicate message, GPS banners). Golden tests optional for key components.

### 19.6 Integration Testing

`integration_test/` runs the check-in and check-out happy paths against a test Supabase project, asserting server-derived status and duration.

### 19.7 Testing Folder Structure

```
test/
├── core/ (utils, error)
├── features/
│   ├── auth/ (usecases, repository, widgets)
│   ├── attendance/ (engine, usecases, repository, widgets)
│   ├── notifications/
│   ├── profile/
│   └── admin/
└── helpers/ (fakes, fixtures, provider_overrides)
integration_test/
└── attendance_flow_test.dart
```

### 19.8 Reference Tests

**Status derivation (unit) — the highest-value tests:**

```dart
void main() {
  group('AttendanceStatus derivation (mirrors server trigger)', () {
    final school = School(
      id: 's', name: 'X', location: GeoPoint(0, 0), allowedRadiusM: 1000,
      timezone: 'Asia/Jakarta', checkinStart: TimeOfDay(hour: 6, minute: 0),
      ontimeThreshold: TimeOfDay(hour: 7, minute: 15),
      checkoutStart: TimeOfDay(hour: 16, minute: 0),
    );

    test('06:00 boundary is allowed and on time', () {
      expect(deriveStatus(school, localTime(6, 0), distanceM: 10),
             (AttendanceStatus.present, ProcessingStatus.valid));
    });
    test('07:15 exactly is present', () {
      expect(deriveStatus(school, localTime(7, 15), distanceM: 10).$1,
             AttendanceStatus.present);
    });
    test('07:16 is late', () {
      expect(deriveStatus(school, localTime(7, 16), distanceM: 10).$1,
             AttendanceStatus.late);
    });
    test('distance == radius is valid', () {
      expect(deriveStatus(school, localTime(6, 30), distanceM: 1000).$2,
             ProcessingStatus.valid);
    });
    test('distance radius+1 is failed_location', () {
      expect(deriveStatus(school, localTime(6, 30), distanceM: 1001).$2,
             ProcessingStatus.failedLocation);
    });
  });
}
```

**Repository failure mapping (unit):**

```dart
test('duplicate insert maps to ValidationFailure.duplicate', () async {
  final remote = _FakeRemote()..throwOnCheckIn = PostgrestException(message: 'DUPLICATE', code: '23505');
  final repo = AttendanceRepositoryImpl(remote: remote, ...online());
  final res = await repo.submitCheckIn(_input());
  expect(res.isLeft(), true);
  res.fold((f) => expect((f as ValidationFailure).reason, ValidationReason.duplicate), (_) {});
});
```

**Widget state (widget):**

```dart
testWidgets('check-out button disabled before 16:00', (tester) async {
  await tester.pumpWidget(ProviderScope(overrides: [
    clockProvider.overrideWith((ref) => Stream.value(dateAt(15, 59))),
    todayAttendanceProvider.overrideWith((ref) async => _checkedInAttendance()),
  ], child: const _HomeHarness()));
  await tester.pump();
  final btn = tester.widget<PrimaryButton>(find.byType(PrimaryButton));
  expect(btn.onPressed, isNull);            // disabled
  expect(find.text('Available from 16:00'), findsOneWidget);
});
```

**RLS isolation (integration, two seeded users):**

```dart
test('teacher cannot read another teacher attendance', () async {
  final asTeacherB = await signIn(teacherB);
  final rows = await asTeacherB.from('attendance').select().eq('teacher_id', teacherA.id);
  expect(rows, isEmpty); // RLS denies
});
test('admin reads same-school attendance', () async {
  final asAdmin = await signIn(adminSameSchool);
  final rows = await asAdmin.from('attendance').select();
  expect(rows, isNotEmpty);
});
```

### 19.9 Coverage Gates & CI Integration

`flutter test --coverage` produces `lcov.info`; CI enforces ≥ 70% overall and blocks merges below. Domain and attendance-engine files must be ~100% covered; a per-path threshold (e.g., via a coverage-check script) guards the engine specifically.

### 19.10 Test Data & Fakes

`test/helpers/` provides: `fixtures.dart` (canonical `Profile`, `School`, `Attendance` builders), `fakes.dart` (`FakeAttendanceRemote`, `FakeLocationService`, `FakeFaceService`), and `provider_overrides.dart` (ready-made override lists for online/offline, teacher/admin). Every test composes these rather than duplicating setup.


---

## 20. CI/CD Strategy

### 20.1 Git Strategy & Branching

Trunk-based with short-lived feature branches. `main` is always releasable; `develop` optional if the team prefers Git Flow, but trunk-based is recommended for velocity.

```mermaid
gitGraph
    commit id: "main"
    branch feature/attendance-checkin
    commit id: "engine"
    commit id: "ui"
    checkout main
    merge feature/attendance-checkin tag: "PR + CI"
    branch feature/admin-dashboard
    commit id: "admin"
    checkout main
    merge feature/admin-dashboard
```

### 20.2 Commit Convention

Conventional Commits: `feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `chore:`, `perf:`, scoped by feature (`feat(attendance): ...`). Enables automated changelog and semver.

### 20.3 Pull Request Rules

- Small, single-purpose PRs; green CI required (analyze + tests).
- At least one review; the §24 checklist must pass.
- No direct pushes to `main`; squash-merge with a Conventional Commit title.

### 20.4 Versioning

Semantic Versioning `MAJOR.MINOR.PATCH+build`. Build number auto-incremented in CI. Tags trigger release builds.

### 20.5 Environment Management

Three flavors (dev/staging/prod) selected via `--dart-define` sets and separate Supabase projects. No secrets in the repo; CI injects them.

### 20.6 Build Pipeline

```mermaid
flowchart LR
    PR[Open PR] --> A[format check]
    A --> B[flutter analyze]
    B --> C[unit + widget tests]
    C --> D[coverage gate >=70%]
    D --> E{branch main + tag?}
    E -- no --> STOP[report status]
    E -- yes --> F[build iOS ipa]
    F --> G[upload TestFlight]
```

### 20.7 Release Strategy

Staging → TestFlight for QA, then promote to App Store. Migrations applied to staging first (Supabase CLI), verified, then to prod. Edge Functions deployed via `supabase functions deploy`. Rollbacks: migrations are forward-only with compensating migrations; app rollback via previous build.

### 20.8 Reference CI Pipeline (GitHub Actions)

```yaml
name: ci
on: { pull_request: {}, push: { branches: [main] } }
jobs:
  build-test:
    runs-on: macos-14
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with: { channel: stable }
      - run: flutter pub get
      - run: dart format --set-exit-if-changed .
      - run: flutter analyze
      - run: flutter test --coverage
      - name: coverage gate
        run: |
          pct=$(lcov --summary coverage/lcov.info 2>/dev/null | grep lines | grep -o '[0-9.]*%' | head -1 | tr -d '%')
          awk "BEGIN{ exit !($pct >= 70) }"
  deploy-supabase:
    if: github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    needs: build-test
    steps:
      - uses: actions/checkout@v4
      - uses: supabase/setup-cli@v1
      - run: supabase db push --project-ref ${{ secrets.SUPABASE_STAGING_REF }}
      - run: supabase functions deploy --project-ref ${{ secrets.SUPABASE_STAGING_REF }}
```

### 20.9 Migration Discipline

Migrations are numbered, forward-only, and reviewed like code. Destructive changes ship as expand→migrate→contract steps across releases (add column/nullable → backfill → enforce → drop old) so a rolling app population never hits a schema it can't read. Staging always receives migrations before production, and the app build that requires a migration is never promoted ahead of it.

### 20.10 Release Checklist

- All CI gates green; coverage ≥ 70%.
- Migrations applied and verified on staging; RLS tests pass.
- Edge Functions deployed; scheduler observed to run on staging.
- TestFlight build validated against the milestone Acceptance Criteria.
- Version bumped (semver) and tagged; changelog generated from Conventional Commits.
- Secrets confirmed present in the target environment; none in the repo.


---

## 21. Environment Configuration

### 21.1 Environments

| Env | Supabase project | Purpose |
|---|---|---|
| Development | `go-attend-dev` | local dev, seeded test data |
| Staging | `go-attend-staging` | QA, migration verification, TestFlight |
| Production | `go-attend-prod` | live |

### 21.2 Environment Variables & Config Files

Injected at build with `--dart-define`:

```
SUPABASE_URL=...
SUPABASE_ANON_KEY=...
ENV=dev|staging|prod
GOOGLE_MAPS_API_KEY=...
```

`core/config/env.dart` reads these via `String.fromEnvironment`. A committed `assets/env/.env.example` documents keys (no values). `flutter_dotenv` is avoided for secrets in favor of compile-time defines so keys aren't bundled as readable assets.

### 21.3 Secrets & API Keys

- Anon key + URL: safe on client (still injected, not committed).
- Service-role key: **only** in Edge Function environment (Supabase dashboard/CLI secrets), never client.
- Google Maps key: restricted by bundle id/platform.
- CI stores all of the above as encrypted secrets.

### 21.4 Configuration Loading Flow

```mermaid
flowchart TD
    CI[CI secrets] -->|--dart-define| App
    App --> Env[env.dart]
    Env --> SBConf[supabase_config.dart]
    SBConf --> Boot[bootstrap: Supabase.initialize]
    Boot --> Scope[ProviderScope overrides envProvider]
```

### 21.5 Flavor Configuration Matrix

| Concern | Development | Staging | Production |
|---|---|---|---|
| Supabase project | dev | staging | prod |
| Logging level | debug | info | warn |
| Analytics | off/no-op | sampled | on |
| Face thresholds | relaxed (test) | production | production |
| Auto check-out | enabled (test tz) | enabled | enabled |
| Seed data | rich fixtures | representative | none |
| Crash reporting | off | on | on |

Selection is via `--dart-define ENV=...` plus per-flavor `--dart-define` sets. `env.dart` exposes typed getters and an `isProd`/`isDev` flag so code paths (e.g., verbose logging) branch cleanly.

### 21.6 Env Reader (Dart)

```dart
class Env {
  final String supabaseUrl, supabaseAnonKey, googleMapsKey;
  final Environment mode;
  const Env({...});
  factory Env.fromDartDefine() => Env(
    supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
    supabaseAnonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
    googleMapsKey: const String.fromEnvironment('GOOGLE_MAPS_API_KEY'),
    mode: Environment.values.byName(
      const String.fromEnvironment('ENV', defaultValue: 'dev')),
  );
  bool get isProd => mode == Environment.prod;
}
enum Environment { dev, staging, prod }
```

Missing required keys fail fast at bootstrap with a clear message, so a misconfigured build never runs against the wrong backend silently.


---

## 22. Technical Risks

| Risk | Impact | Likelihood | Mitigation |
|---|---|---|---|
| GPS drift / urban canyon | False out-of-range | Med | client gates 1000m before face verify + server re-rejects `OUT_OF_RANGE` (no row) |
| Mock location spoofing | Fake valid attendance | Med | `geolocator` mock flag; server re-derivation; flag anomalies; future device-integrity checks |
| Camera/ML Kit variance | Face step friction | Med | tunable thresholds; clear guidance; retry; performance mode tuning |
| Clock manipulation | Wrong status | Low | server time authoritative; ignore client clock for status |
| Supabase rate/connection limits | Realtime/read failures | Low-Med | filtered subscriptions; pagination; backoff; cache reads |
| Edge Function/cron missed run | Missed reminders/auto-checkout | Low | idempotent scheduler; frequent cadence; catch-up logic at next run |
| Offline write ambiguity | Lost/dup attendance | Med | MVP gates writes online; phase-2 idempotency keys + unique index |
| Battery drain (location/camera) | User dissatisfaction | Med | acquire location only during check-in; dispose camera/detector promptly |
| Notification limits (iOS) | Reminders not seen | Med | in-app feed as source of truth; APNs in phase 2; local notifications foreground |
| Photo storage growth | Cost | Low | compress images; retention policy; lifecycle rules |
| RLS misconfiguration | Data leak | High if wrong | deny-by-default; RLS tests with two roles in CI; review gate |

```mermaid
flowchart LR
    subgraph Mitigation Pillars
        S[Server authority] 
        I[Idempotency]
        F[Filtered realtime]
        C[Cache reads]
        T[RLS tests]
    end
```

### 22.1 Deep-Dive Mitigations

**GPS reliability.** Urban/indoor environments degrade fixes. Mitigation: request high accuracy only during check-in, take the best of a short position stream (not a single sample), show the live distance so the user can self-correct position, and reject out-of-range attempts before face verification (client gate) and again server-side (`OUT_OF_RANGE`) so no partial row is created.

**Location spoofing.** A determined user can mock GPS. Mitigation stack: read `geolocator`'s mock flag and refuse to mark such attempts valid; recompute geofence validity server-side from stored coordinates; log anomalies for admin review; and (roadmap) add device-integrity attestation. The face+liveness factor further raises the cost of fully automated spoofing.

**Scheduler reliability.** A missed cron tick could skip reminders or a closure. Mitigation: run every 15 minutes (not once), make each run idempotent and catch-up-capable (it acts on *current* open rows and the current local time, so the next run corrects a miss), and alert on consecutive failures. Auto check-out at 04:00 tolerates a late run because it targets any still-open row.

**Supabase limits.** Realtime connections and request rates are bounded. Mitigation: filter every subscription server-side, paginate all lists, cache reads, back off on transient errors, and patch single rows rather than refetch. These keep the app well within typical limits and degrade gracefully under pressure.

**Battery.** Continuous location/camera use drains battery. Mitigation: acquire location only during the check-in window (never a background watcher in MVP), dispose the camera and ML Kit detector immediately after capture, and avoid unnecessary rebuilds that keep the GPU busy.

**iOS notification constraints.** Local notifications and (later) APNs have delivery caveats. Mitigation: treat the in-app `notifications` table as the source of truth so nothing is lost even if a system notification isn't seen; add APNs in phase 2 for timely nudges.

### 22.2 Risk Acceptance & Residual Risk

The MVP knowingly accepts: (a) no true offline attendance capture (residual: teachers in dead zones must reach connectivity — acceptable given school Wi-Fi and the client-side gating); (b) liveness that resists photos but not sophisticated video replay (residual: mitigated by roadmap recognition); (c) reliance on Supabase availability (residual: mitigated by cache-first reads and clear offline UX). Each residual risk has a roadmap path and does not compromise data integrity.


---

## 23. Future Scalability

The architecture is deliberately shaped so roadmap items are additive, not disruptive.

```mermaid
mindmap
  root((Go Attendance))
    Platforms
      Web Dashboard
      Desktop
    Multi-tenancy
      Multiple Schools
      Multiple Branches
      Role Expansion
    Attendance+
      QR Attendance
      Shift Scheduling
      Leave Management
    Enterprise
      Payroll Integration
      Attendance Analytics
    Identity
      AI Face Recognition
      Biometric Auth
```

- **Web/Desktop dashboard:** the framework-free domain layer is reusable; a Flutter Web admin or a separate client consumes the same repositories/RPCs. RLS already isolates data.
- **Multiple schools/branches per teacher:** introduce a `teacher_schools` join and make `school_id` on attendance derive from the active assignment; geofence per school. RLS policies extend to membership checks.
- **Role expansion:** `role` is a text+CHECK column; add roles (e.g., `principal`) and corresponding policies without schema upheaval.
- **QR attendance:** add a factor to the check-in orchestration; the engine already composes independent validators.
- **Shift scheduling:** move fixed time windows into a `shifts` table referenced by attendance; the derivation trigger reads the applicable shift instead of school defaults.
- **Leave management:** `leave_requests` is already modeled; wire an approval RPC and admin UI; absent-derivation consults approved leave.
- **Payroll/analytics:** consume the materialized views/exports; append-only attendance is analytics-friendly.
- **Face recognition/biometrics:** swap `FaceService` and add enrollment; attendance schema unchanged.

The key enablers are: server-authoritative rules (so new clients inherit correctness), a narrow infrastructure seam (so SDK swaps are local), and RLS-based isolation (so multi-tenant growth is a policy change, not a rewrite).

### 23.1 Concrete Extension Paths

**Multiple schools per teacher.**
```sql
create table public.teacher_schools (
  teacher_id uuid references public.profiles(id),
  school_id uuid references public.schools(id),
  is_active boolean default true,
  primary key (teacher_id, school_id)
);
```
Attendance's `school_id` becomes the active assignment at check-in; the derivation trigger reads that school's geofence and windows. RLS extends admin visibility to membership rather than a single `school_id`. No change to the attendance engine's logic — only the source of the school parameters.

**Shift scheduling.**
```sql
create table public.shifts (
  id uuid primary key default gen_random_uuid(),
  school_id uuid references public.schools(id),
  name text, checkin_start time, ontime_threshold time, checkout_start time
);
alter table public.attendance add column shift_id uuid references public.shifts(id);
```
The derivation trigger prefers the attendance row's shift windows over the school defaults when present. Fixed windows become a special case of a single default shift, so the change is backward-compatible.

**Leave management.** `leave_requests` already exists; add an approval RPC guarded by admin role and an admin review screen. Absence derivation (a future job) marks teachers with no attendance and no approved leave as absent, feeding recap accuracy.

**QR attendance / additional factors.** The check-in controller already composes independent validators (location, face). Adding a QR factor is a new validator inserted into the orchestration and an optional `qr_verified` evidence column; the engine's decision structure is unchanged.

**Face recognition / biometrics.** Add `face_templates(user_id, embedding)` and an enrollment flow; reimplement `FaceService.verify()` to compare a live embedding against the template. The attendance schema (a photo URL + a passed gate) is untouched, so no downstream code changes.

**Web/desktop admin.** The domain and data layers are framework-portable. A Flutter Web (or separate) admin client reuses the repositories and RPCs; RLS already enforces isolation, so the new surface inherits security for free.

### 23.2 What Would Force a Refactor (and why it won't happen soon)

The only changes that would force structural refactoring are: replacing Supabase entirely (mitigated by the service seam and repository interfaces — swap datasources, keep domain), or moving from single- to true multi-tenant SaaS with cross-school admins (mitigated by RLS being policy-driven). Both are anticipated at the seams, so even these are contained rather than pervasive.

```mermaid
flowchart LR
    MVP[MVP: single school] --> M[Multi-school join table]
    M --> SH[Shifts table]
    SH --> LV[Leave approval]
    LV --> AN[Analytics / MViews]
    AN --> REC[Face recognition]
    REC --> WEB[Web/Desktop admin]
    style MVP fill:#eefaf0
```


---

## 24. AI Development Guidelines

### 24.1 Development Order (strict)

```mermaid
flowchart TD
    M0[M0 Foundation: migrations, RLS, buckets, scaffold, bootstrap] --> M1[M1 Auth]
    M1 --> M2[M2 Home + Location]
    M2 --> M3[M3 Check-In engine + Face]
    M3 --> M4[M4 Check-Out]
    M4 --> M5[M5 History/Detail/Notifications/Profile]
    M5 --> M6[M6 Scheduler Edge Function]
    M6 --> M7[M7 Admin]
    M7 --> M8[M8 Hardening: offline cache, a11y, perf, tests]
```

Build in this order; each milestone must pass its Acceptance Criteria (PRD §18) before the next.

### 24.2 Feature Dependencies

- Everything depends on **M0** (schema + RLS + config).
- **Auth** provides `currentProfileProvider` required by Home, Attendance, Admin.
- **Attendance engine** depends on Location, Face, Storage services.
- **Scheduler** depends on the attendance schema and notification table.
- **Admin** depends on RLS and existing attendance data.

### 24.3 Coding Rules (non-negotiable)

1. Respect the Dependency Rule; domain imports nothing outward.
2. No business rule lives only on the client; time/geofence/role decisions are server-authoritative.
3. Every use case returns `Either<Failure, T>`; no untyped exceptions reach the UI.
4. Every screen implements loading/empty/success/error.
5. No SDK import outside `services/`.
6. No cross-feature imports except via domain/shared.
7. Secrets only via `--dart-define`; service-role key never on client.
8. Every new table ships with RLS enabled in the same migration.

### 24.4 Architecture Constraints

- Feature-first Clean Architecture, Riverpod DI, GoRouter, Hive cache, Supabase backend — as specified. Do not substitute Bloc, Provider-only, Navigator 1.0, or a custom backend.
- Enums as text+CHECK; UUID PKs; `timestamptz` UTC; school-tz evaluation.

### 24.5 Refactoring Rules

Refactor within a layer freely; never leak a lower layer upward. When extracting, prefer moving logic *down* toward domain/services. Keep public APIs of repositories/use cases stable; change impls behind interfaces. No speculative abstraction beyond documented roadmap seams.

### 24.6 File Creation Rules

- Create files in the correct slice; one public class per file.
- Add a matching test file under `test/` mirroring the path.
- New feature → create `data/domain/presentation` subfolders even if some are thin.
- Update `routes.dart` and the router when adding a screen.

### 24.7 Testing Requirements

- Unit-test every use case and the attendance engine, including all boundary cases.
- Widget-test each screen's four states and rule-driven UI.
- Add/extend RLS integration tests when touching policies.
- Coverage gate ≥ 70%; do not merge below.

### 24.8 Definition of Done

A feature is Done when: (1) its PRD Acceptance Criteria pass; (2) all four UI states exist; (3) server-side rules are enforced (RLS/trigger/RPC) where specified; (4) typed failures are handled with recovery actions; (5) tests pass and coverage holds; (6) `flutter analyze` is clean; (7) it degrades gracefully offline; (8) docs/comments reference the relevant rule ids.

### 24.8.1 Milestone Exit Criteria

| Milestone | Must be true to proceed |
|---|---|
| M0 Foundation | migrations apply cleanly; RLS on all tables; two-user RLS tests pass; buckets exist; app boots to Splash |
| M1 Auth | register/login/forgot work; session restores; role redirect correct; logout clears Keychain |
| M2 Home+Location | today status renders from cache then remote; live GPS distance shown; permission flow handled |
| M3 Check-In | full orchestration works online; server derives status; duplicate blocked by DB; out-of-range persists flagged |
| M4 Check-Out | 16:00 gate enforced client+server; duration computed by trigger; evidence captured |
| M5 History/Notif/Profile | ranged history + detail; realtime feed + badge; profile edit + avatar |
| M6 Scheduler | reminders 20:00–04:00; auto check-out at 04:00; idempotent across runs |
| M7 Admin | dashboard stats; realtime today; teacher list/detail; recap; charts — all RLS-scoped |
| M8 Hardening | offline cache; a11y; perf budgets met; coverage ≥ 70%, engine ~100% |

### 24.10 File Creation Examples (agent guidance)

Adding a new use case "GetHolidays":
1. `features/attendance/domain/repositories/holiday_repository.dart` — add method if missing.
2. `features/attendance/domain/usecases/get_holidays.dart` — `class GetHolidays { ... call() }`.
3. `features/attendance/data/datasources/holiday_remote_datasource.dart` — Supabase query.
4. `features/attendance/data/repositories/holiday_repository_impl.dart` — implement + map failures.
5. `features/attendance/presentation/providers/holiday_providers.dart` — `FutureProvider`.
6. `test/features/attendance/get_holidays_test.dart` — unit test with a fake datasource.

Never create a screen without: a route constant in `routes.dart`, a router entry, a provider it watches, and all four UI states. Never create a table migration without RLS enablement and a policy test in the same PR.

### 24.11 Prohibited Shortcuts

- Do not bypass the repository to call Supabase from a widget or provider "just for now."
- Do not compute or trust final `status`/`is_late`/`processing_status` on the client.
- Do not store tokens outside secure storage.
- Do not add a table without RLS, or a policy without a test.
- Do not catch and ignore errors; map them to `Failure`.
- Do not introduce a new state-management or navigation library.
- Do not hardcode secrets or embed the service-role key anywhere in the app.

### 24.9 Code Review Checklist

```mermaid
flowchart TD
    A[Dependency Rule respected?] --> B[Server-authoritative rules?]
    B --> C[RLS enabled + tested for new tables?]
    C --> D[Typed Failures, no silent catch?]
    D --> E[All four UI states?]
    E --> F[No SDK import outside services/?]
    F --> G[No cross-feature imports?]
    G --> H[Secrets via dart-define only?]
    H --> I[Tests + coverage + analyze clean?]
    I --> J[Boundary cases covered?]
    J --> K[Approve]
```

- [ ] Dependency Rule respected (domain has no outward imports).
- [ ] Time/geofence/role decisions validated server-side.
- [ ] New tables have RLS enabled and a policy test.
- [ ] Use cases return typed failures; UI maps them to actions.
- [ ] Loading/empty/success/error implemented.
- [ ] SDKs only in `services/`; no cross-feature imports.
- [ ] Secrets via `--dart-define`; no service-role key on client.
- [ ] Unique index / duplicate rule intact.
- [ ] Tests added; coverage ≥ 70%; analyzer clean.
- [ ] Boundary times and geofence edges tested.

---

## Appendix A — Consolidated Sequence: End-to-End Check-In

```mermaid
sequenceDiagram
    autonumber
    participant U as Teacher
    participant UI as CheckInScreen
    participant C as checkInController
    participant LOC as LocationService
    participant F as FaceService
    participant ST as StorageService
    participant R as AttendanceRepository
    participant RPC as rpc_submit_check_in
    participant TR as trigger derive_status
    participant DB as attendance

    U->>UI: tap Check In
    UI->>C: submit()
    C->>LOC: currentPosition()
    LOC-->>C: pos + distance
    C->>F: verify()
    F-->>C: passed + bytes
    C->>ST: upload(bytes)
    ST-->>C: photoUrl
    C->>R: submitCheckIn(pos,distance,photoUrl)
    R->>RPC: call(...)
    RPC->>DB: insert(advisory status)
    DB->>TR: before insert
    TR-->>DB: status/processing_status derived
    RPC-->>R: persisted row
    R-->>C: Right(Attendance)
    C-->>UI: AsyncData -> success
    UI-->>U: show status + duration/late/valid
```

## Appendix B — Consolidated State Flow: App Session

```mermaid
stateDiagram-v2
    [*] --> Splash
    Splash --> Login: no session
    Splash --> TeacherHome: session + role=teacher
    Splash --> AdminHome: session + role=admin
    Login --> TeacherHome: success (teacher)
    Login --> AdminHome: success (admin)
    TeacherHome --> Login: logout / expired
    AdminHome --> Login: logout / expired
    TeacherHome --> CheckIn: tap
    CheckIn --> Face --> Submitting --> TeacherHome
    TeacherHome --> CheckOut: >=16:00
    CheckOut --> Face
```

## Appendix C — Rule → Implementation Traceability

| Business rule (PRD) | Enforcement point (TDD) |
|---|---|
| 06:00 earliest check-in | client disable + `rpc_submit_check_in` TOO_EARLY |
| ≤07:15 present / >07:15 late | `derive_attendance_status` trigger |
| 16:00 checkout gate | client disable + update guard/RPC |
| reminders 20:00–04:00 /15m | `attendance-scheduler` + pg_cron |
| auto check-out 04:00 | `attendance-scheduler` + duration trigger |
| geofence ≤1000m valid | client Haversine + trigger `processing_status` |
| out-of-range rejected, no row | client gate + RPC raise `OUT_OF_RANGE` |
| one row per day | `UNIQUE(teacher_id, attendance_date)` |
| face required | orchestration gate + mandatory `*_photo_url` |
| role authority | `profiles.role` + RLS |
| teacher isolation / admin same-school | RLS policies |

## Appendix D — Screen-by-Screen Build Specification

For each screen: providers watched, key widgets, states, navigation. Agents build against this table.

### Teacher screens

**SplashScreen** — watches `splashProvider`. Shows logo + spinner. States: loading → redirect. Nav: `/home`, `/admin`, or `/login`.

**LoginScreen** — watches `authControllerProvider`. Widgets: email/password fields, `PrimaryButton`, links to register/forgot. States: idle/loading/error(inline). Nav: role redirect on success.

**RegisterScreen** — watches `authControllerProvider`. Widgets: full name, email, NIP, phone, school picker, password + confirm. Validates client-side; server enforces uniqueness. Nav: verification notice → login.

**ForgotPasswordScreen** — watches `authControllerProvider`. Widget: email + submit. States: idle/loading/sent/error. Nav: back to login.

**HomeScreen** — watches `clockProvider`, `currentProfileProvider`, `todayAttendanceProvider`, `locationStreamProvider`, `schoolProvider`, `monthlySummaryProvider`, `connectivityProvider`. Widgets: greeting, `RealtimeClock`, `StatusCard`, `GpsIndicator` + distance, primary action button (Check-In/Check-Out with disabled reasons), summary chips, offline banner. States: all four. Nav: `/checkin`, `/checkout`.

**CheckInScreen** — watches `checkInControllerProvider`, `locationStreamProvider`, `schoolProvider`. Widgets: `MiniMap` (school circle + pin), distance readout, Continue (gated). States: idle/submitting/error. Nav: `/face` → success → `/home`.

**CheckOutScreen** — analogous to CheckIn; watches `checkOutControllerProvider`; enabled only ≥ 16:00 with existing check-in.

**FaceVerificationScreen** — watches `faceControllerProvider`. Widgets: camera preview, `FaceOverlay`, guidance text, liveness prompt. States: detecting/guidance/capturing/done/error. Returns result to caller.

**HistoryScreen** — watches `historyProvider(range)`. Widgets: range segmented control, status filter, date search, `ListView.builder` of `HistoryListItem`. States: all four + paginating. Nav: `/attendance/:id`.

**AttendanceDetailScreen** — watches `attendanceDetailProvider(id)`. Widgets: status chip, times, duration, map of check-in/out points, evidence photos (signed). States: loading/data/error.

**NotificationsScreen** — watches `notificationsProvider`, `unreadCountProvider`. Widgets: typed list rows, read/unread styling, mark-all-read. Nav: deep links.

**ProfileScreen** — watches `profileProvider`. Widgets: avatar, identity fields, edit/change-password/settings/logout. Nav: sub-screens.

**ProfileEditScreen / ChangePasswordScreen** — watch respective controllers; optimistic update with rollback / password change with validation.

**SettingsScreen** — watches `settingsProvider`. Widgets: notification toggle, clear cache, about. Persists to Hive.

### Admin screens

**AdminDashboardScreen** — watches `adminDashboardProvider`, `todayAttendanceAdminProvider`. Widgets: headline `StatCard`s (present/late/absent/checked-out), realtime today feed. States: all four.

**AdminTodayScreen** — watches `todayAttendanceAdminProvider` (realtime). Widgets: filterable list; tap → detail.

**TeacherListScreen** — watches `teacherListProvider`. Widgets: searchable, paginated list. Nav: `/admin/teacher/:id`.

**TeacherDetailScreen** — watches `teacherDetailProvider(id)`. Widgets: teacher header, recent attendance, monthly mini-stats.

**RecapScreen** — watches `recapProvider(range)`. Widgets: date-range picker, per-teacher recap table, export placeholder.

**StatisticsScreen** — watches `monthlyStatsProvider(month)`. Widgets: `ChartPanel` (bar/line via fl_chart), month selector.

## Appendix E — pubspec.yaml (reference)

```yaml
name: go_attendance
environment:
  sdk: ^3.4.0
dependencies:
  flutter:
    sdk: flutter
  supabase_flutter: ^2.5.0
  flutter_riverpod: ^2.5.0
  riverpod_annotation: ^2.3.0
  go_router: ^14.0.0
  hive: ^2.2.0
  hive_flutter: ^1.1.0
  flutter_secure_storage: ^9.2.0
  google_maps_flutter: ^2.6.0
  geolocator: ^12.0.0
  google_mlkit_face_detection: ^0.11.0
  camera: ^0.11.0
  fl_chart: ^0.68.0
  connectivity_plus: ^6.0.0
  flutter_local_notifications: ^17.0.0
  dartz: ^0.10.1
  freezed_annotation: ^2.4.0
  json_annotation: ^4.9.0
  intl: ^0.19.0
  timezone: ^0.9.0
  logger: ^2.3.0
  cached_network_image: ^3.3.0
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
  flutter_lints: ^4.0.0
  build_runner: ^2.4.0
  riverpod_generator: ^2.4.0
  freezed: ^2.5.0
  json_serializable: ^6.8.0
  mocktail: ^1.0.0
```
Versions are indicative; pin exact versions in `pubspec.lock` and upgrade deliberately (§17).

## Appendix F — iOS Configuration Checklist

- `Info.plist`: `NSLocationWhenInUseUsageDescription`, `NSCameraUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription` (if background needed later), background modes (remote notifications — phase 2).
- Google Maps API key in `AppDelegate`/`Info.plist`, restricted to the app's bundle id.
- Keychain sharing entitlement disabled unless needed; secure storage accessibility set to device-only.
- Push entitlement + APNs key (phase 2).
- Minimum iOS version aligned with plugin requirements (ML Kit, Maps).

## Appendix G — Glossary

- **Attendance day:** the school-local calendar date used for the daily unique constraint; not necessarily `date(check_in_at)` in UTC.
- **Advisory value:** a client-proposed field (e.g., proposed status) that the server may override; never trusted for integrity.
- **Derivation:** server-side computation of `status`, `is_late`, `processing_status`, and `working_duration_min` via triggers/RPC.
- **Fail-open persistence:** every attendance attempt is recorded even when non-compliant, then flagged, rather than dropped.
- **Geofence:** the circular region (`school.location`, `allowed_radius_m`) within which a check-in is `valid`.
- **Idempotency key:** a client-generated identifier ensuring at-most-once effect for queued/retried writes.
- **Infrastructure seam:** the `services/` interfaces isolating SDKs so vendors can be swapped locally.
- **Processing status:** `valid` or `failed_location`; orthogonal to `status`.
- **RLS:** PostgreSQL Row-Level Security; the app's authorization boundary.
- **Server-authoritative:** decided by Postgres/Edge Functions using server time and stored evidence, not the client.

## Appendix H — AI Agent Quick-Start

1. Read this TDD and the PRD end-to-end before writing code. Do not invent architecture.
2. Implement **M0** first: run migrations `0001`→`0015`, create buckets, enable RLS, verify with the two-user RLS tests.
3. Scaffold `lib/` exactly per §3; create `bootstrap.dart`, `app.dart`, `env.dart`, the `services/` interfaces, and the `core/` error/router/theme.
4. Build features in the §24 order. For each: define domain (entities, interfaces, use cases) → data (DTOs, datasources, repository impl) → presentation (providers, screens, widgets) → tests.
5. Enforce the invariants: domain imports nothing outward; SDKs only in `services/`; every use case returns `Either<Failure, T>`; every screen has four states; server decides all time/geofence/role outcomes.
6. Run `dart format`, `flutter analyze`, and `flutter test --coverage` before every PR; keep coverage ≥ 70% and ~100% on the attendance engine.
7. Use the §24.9 checklist as the definition of a mergeable PR.
8. When in doubt, prefer the more scalable, secure, and testable option — and encode any business rule server-side.

---

*End of Document — Go Attendance TDD v1.0*
