# Go Attendance — Product Requirements Document (PRD)

**Product Name:** Go Attendance
**Product Type:** Mobile Attendance Application for Teachers
**Platform:** iOS (Flutter, latest stable)
**Backend:** Supabase (PostgreSQL, Auth, Storage, Realtime, Edge Functions)
**Document Version:** 1.0
**Status:** Approved for Development
**Document Owner:** Product Management
**Intended Audience:** Product, Engineering, QA, and AI coding agents (Claude Code, Cursor, Windsurf, GitHub Copilot, Codex, OpenCode)

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Product Vision](#2-product-vision)
3. [Product Goals](#3-product-goals)
4. [User Personas](#4-user-personas)
5. [Scope and Assumptions](#5-scope-and-assumptions)
6. [Functional Requirements](#6-functional-requirements)
7. [Business Rules](#7-business-rules)
8. [User Flows](#8-user-flows)
9. [Navigation Flow](#9-navigation-flow)
10. [Screen Specifications](#10-screen-specifications)
11. [Admin Module Specifications](#11-admin-module-specifications)
12. [Database Design](#12-database-design)
13. [Supabase Architecture](#13-supabase-architecture)
14. [Application Architecture](#14-application-architecture)
15. [Security Requirements](#15-security-requirements)
16. [Non-Functional Requirements](#16-non-functional-requirements)
17. [Edge Cases](#17-edge-cases)
18. [Acceptance Criteria](#18-acceptance-criteria)
19. [Future Roadmap](#19-future-roadmap)
20. [Appendix](#20-appendix)

---

## 1. Executive Summary

Go Attendance is a production-grade mobile attendance management application built for teachers and their supervising administrators. It replaces manual sign-in sheets and legacy fingerprint terminals with a smartphone-native workflow that couples **GPS geofencing**, **on-device face verification**, and **strict time-window validation** to produce trustworthy, tamper-resistant attendance records.

Teachers use the app to check in and check out of their assigned school. Each attendance event is validated against three independent controls before it is accepted as *Valid*: the teacher must be physically within the school geofence, must pass a live face-detection check, and must act within permitted time windows. Records that fail one or more controls are still persisted for auditability but are flagged with a non-valid processing status so administrators retain full visibility.

Administrators receive a dedicated dashboard that surfaces daily attendance, per-teacher history, aggregate statistics, and monthly recaps. Admin authority is derived from a role stored in the database — never hardcoded — so access control is centrally managed and auditable.

The backend is entirely Supabase: PostgreSQL for relational storage, Supabase Auth for identity, Storage for attendance photos and profile images, Realtime for live dashboard updates, and Edge Functions for scheduled server-side logic such as auto check-out and reminder dispatch. Row Level Security (RLS) enforces that teachers can only read and write their own data while admins have read access across their school.

This document is the single source of truth for the entire build. It specifies every screen, every business rule, the complete data model, the Supabase architecture, the recommended Flutter architecture, security requirements, edge cases, and measurable acceptance criteria in Given/When/Then form. It is written to be executed directly by AI coding agents without further clarification.

### 1.1 Key Differentiators

- **Three-factor attendance validation** (location + face + time) rather than a single check-in tap.
- **Fail-open persistence, fail-closed validity**: every attempt is recorded; only compliant attempts count as valid.
- **Server-authoritative time and scheduling** through Edge Functions and cron, preventing client clock manipulation.
- **Auto check-out** safety net so teachers who forget to check out do not produce open-ended records.
- **Enterprise-grade RLS** ensuring data isolation between teachers and controlled admin visibility.

### 1.2 Success Metrics

| Metric | Target |
|---|---|
| Valid check-in success rate on first attempt | ≥ 95% |
| Median check-in flow completion time | ≤ 20 seconds |
| False geofence rejections (within true radius) | ≤ 1% |
| Auto check-out incidence | ≤ 3% of daily records |
| Crash-free session rate | ≥ 99.5% |
| Admin dashboard data freshness (realtime) | ≤ 5 seconds |

---

## 2. Product Vision

To give every teacher a fast, fair, and trustworthy way to record their presence, and to give every administrator a real-time, defensible view of their staff's attendance — without paper, without shared terminals, and without disputes over whether an entry was real.

Go Attendance aims to feel like an enterprise HRIS attendance module condensed into a single, focused mobile app: reliable under poor connectivity, honest about failures, and secure by default. Where a portfolio CRUD app would simply store a timestamp, Go Attendance treats each attendance event as a validated transaction with provenance — who, where, when, and with what proof.

---

## 3. Product Goals

**G1 — Trustworthy attendance.** Every valid record must be backed by verifiable location, face, and time evidence.

**G2 — Zero-dispute records.** Administrators must be able to justify any status (Valid, Late, Auto Check-Out, Failed Location Validation) from stored evidence.

**G3 — Frictionless daily use.** A compliant teacher should complete check-in in under 20 seconds from cold app open.

**G4 — Central, auditable authorization.** Roles live in the database; RLS enforces isolation; no client-side privilege.

**G5 — Resilience.** The app must degrade gracefully offline, recover cleanly, and never silently lose an attendance attempt.

**G6 — Extensibility.** Architecture must allow future modules (leave requests, multiple schools, shift management, payroll) without rewrites.

---

## 4. User Personas

### 4.1 Persona: Sari — The Teacher

- **Age:** 34. **Role:** Primary school teacher. **Tech comfort:** Moderate.
- **Context:** Arrives between 06:30 and 07:10 most days; occasionally late due to traffic. Carries a mid-range iPhone.
- **Goals:** Check in quickly, know immediately whether she's on time, never worry about forgetting to check out.
- **Frustrations:** Old fingerprint machine queues; disputes when the machine "didn't register" her.
- **Needs from the app:** Instant, unambiguous status; clear GPS/distance feedback; reliable notifications.

### 4.2 Persona: Pak Budi — The Administrator

- **Age:** 47. **Role:** Vice-principal responsible for staff attendance.
- **Tech comfort:** Moderate; lives in dashboards and monthly reports.
- **Goals:** See at a glance who is in today, who was late, who hasn't checked out; produce monthly recaps.
- **Frustrations:** Manually tallying paper sheets; no evidence when a teacher disputes a "late" mark.
- **Needs from the app:** Real-time daily view, per-teacher drill-down, monthly statistics, evidence (photo, coordinates) on each record.

### 4.3 Role Summary

| Capability | Teacher | Admin |
|---|:---:|:---:|
| Register / Login / Logout | ✅ | ✅ |
| Check In / Check Out | ✅ | ❌ (admins do not clock in via this flow in MVP) |
| View own attendance history | ✅ | ✅ (own) |
| Manage own profile | ✅ | ✅ |
| Receive notifications | ✅ | ✅ |
| View admin dashboard | ❌ | ✅ |
| View all teachers' attendance | ❌ | ✅ |
| View statistics & recaps | ❌ | ✅ |
| Manage teacher accounts | ❌ | ✅ (future enhancement) |

### 4.4 Day-in-the-Life: Sari (Teacher)

06:52 — Sari parks at school and opens Go Attendance. The Home screen already shows the ticking clock, a green GPS indicator, and "You are 40 m from school." She taps Check In. The mini-map confirms she's inside the geofence; the face screen prompts her to blink; a photo is captured and uploaded. Within seconds she sees "Checked in — On time" and a success notification. The whole flow took under 15 seconds.

15:58 — Sari tries to check out. The button is greyed with "Available from 16:00." At 16:04 she taps it, passes the face check, and sees her working duration: 9h 12m.

Another day she arrives at 07:22. Check-in still succeeds but the status reads "Late," and she receives two notifications (success + late). She is never blocked from recording the truth.

### 4.5 Day-in-the-Life: Pak Budi (Admin)

07:20 — Pak Budi opens the Admin Dashboard. Headline cards show 22 present, 3 late, 5 not yet checked in. The Today list updates live as stragglers arrive. He taps a late teacher to see the exact time, distance, and attendance photo — enough evidence to resolve any dispute. At month end he opens the Recap, selects the date range, and reads per-teacher totals to compile his report.


---

## 5. Scope and Assumptions

### 5.1 In Scope (MVP)

- Teacher authentication (register, login, forgot password, session, logout).
- Home dashboard with realtime clock, GPS status, distance, today's status, summary, quick menu, notifications.
- Check-in with GPS validation, face verification, timestamp.
- Check-out with time-gating (≥ 16:00) and face verification.
- Late reminder notifications and automatic auto check-out via server scheduling.
- Attendance history (daily/weekly/monthly/yearly) with filter, search, and detail.
- Notifications module with types, read status, and history.
- Teacher profile with edit and change password.
- Admin module: dashboard, statistics, today's attendance, teacher list, recap, attendance detail, teacher detail, monthly statistics, charts, search, filter.

### 5.2 Out of Scope (MVP) — see Future Roadmap

QR attendance, multi-school assignment, shift management, leave/permission requests, biometric (true face recognition) auth, payroll, web admin, PDF/Excel export, dark mode, multi-language, offline attendance write-sync, Android build.

### 5.4 Dependencies and Constraints

- **Platform:** iOS only in MVP (Flutter). Android is a fast-follow but out of MVP scope; the codebase must not adopt iOS-only patterns that would block it.
- **Device capabilities:** front camera and location services are hard requirements for attendance; the app must clearly degrade (block attendance, explain why) when they are unavailable or denied.
- **Connectivity:** attendance writes require connectivity in MVP; reads are cached.
- **Supabase limits:** design queries and Realtime subscriptions to be filtered (by school/date/user) to stay within reasonable connection and row limits.
- **Time correctness:** all business-time evaluation depends on the school's IANA timezone; the app bundles `timezone` data and never trusts the device timezone for rule evaluation.

### 5.5 Non-Goals (explicit)

- No identity-matching biometric in MVP (detection only).
- No admin mutation of teacher attendance records.
- No cross-school visibility for any single admin.
- No manual override of computed status by teachers.


### 5.3 Assumptions

- Each teacher belongs to exactly one school in MVP (`profiles.school_id`).
- School coordinates and allowed radius are configured per school in the `schools` table.
- The device supplies location and camera permissions; the app cannot function without them for attendance.
- All time-window rules use the **school's timezone**, stored per school, and are evaluated server-side where correctness matters.
- Face verification in MVP = **liveness-assisted face *detection*** via Google ML Kit (a real, present, single face), not identity matching. Identity matching is a future enhancement.

---

## 6. Functional Requirements

This section enumerates each feature. Screen-level detail (components, states, validation) is in [Section 10](#10-screen-specifications); measurable criteria are in [Section 18](#18-acceptance-criteria).

### 6.1 Authentication

**FR-AUTH-1 Splash Screen.** On launch, show branded splash while the app restores session, checks connectivity, and resolves the initial route (onboarding/login vs. home vs. admin).

**FR-AUTH-2 Register.** A teacher registers with full name, email, password, NIP, phone, and school selection. Account is created via Supabase Auth; a `profiles` row is created with `role = 'teacher'` by default. Email verification is required before first login (configurable).

**FR-AUTH-3 Login.** Email + password authentication through Supabase Auth. On success, route by `profiles.role`.

**FR-AUTH-4 Forgot Password.** Email-based password reset using Supabase Auth recovery flow.

**FR-AUTH-5 Session Management.** Persist session; auto-refresh tokens; restore on cold start; route accordingly.

**FR-AUTH-6 Secure Token Storage.** Store the Supabase session/refresh token in iOS Keychain via `flutter_secure_storage`. Never store tokens in plain `SharedPreferences`.

**FR-AUTH-7 Logout.** Clear session, secure storage, and cached user state; return to login.

### 6.2 Home Dashboard

**FR-HOME-1** Display current date and a **realtime** ticking clock (updates at least every second).

**FR-HOME-2** Display a time-aware greeting (Good morning/afternoon/evening) with the teacher's first name.

**FR-HOME-3** Display today's attendance status: Not Checked In / Checked In (on time) / Checked In (Late) / Checked Out / Auto Check-Out.

**FR-HOME-4** Display current GPS status (Acquiring / Ready / Denied / Disabled) and the live distance to the assigned school in meters.

**FR-HOME-5** Display an attendance summary for the current month (present, late, auto check-out counts).

**FR-HOME-6** Provide a quick menu (Check In/Out, History, Notifications, Profile).

**FR-HOME-7** Show upcoming/unread notifications preview.

### 6.3 Attendance Check-In

**FR-CI-1** Check-in is only enabled from **06:00** (school time).

**FR-CI-2** On-time threshold is **07:15**. Check-in at or before 07:15 → status `present`. After 07:15 → status `late` (still accepted).

**FR-CI-3** Check-in requires, in order: (a) GPS validation, (b) face verification, (c) timestamp recording.

**FR-CI-4** Only one check-in per teacher per calendar day (school time). Duplicate attempts are blocked with a clear message.

**FR-CI-5** If GPS distance > **1000m**, check-in is rejected before face verification and rejected again by the server with `OUT_OF_RANGE`. No attendance row is created. The teacher sees: "Anda berada di luar jangkauan, mohon coba lagi".

### 6.4 Attendance Check-Out

**FR-CO-1** Check-out is disabled before **16:00** (button visibly disabled with reason).

**FR-CO-2** From 16:00 onward, check-out is allowed; there is no maximum check-out time.

**FR-CO-3** Check-out requires face verification and records a timestamp; GPS is captured for evidence.

**FR-CO-4** Check-out computes and stores working duration (check-out − check-in).

**FR-CO-5** Check-out is only possible if a check-in exists for the day; otherwise it is blocked.

### 6.5 Late Reminder & Auto Check-Out

**FR-REM-1** If a teacher has checked in but not checked out by **20:00**, the system sends a check-out reminder.

**FR-REM-2** Reminders repeat every **15 minutes** after 20:00.

**FR-REM-3** Reminders stop at **04:00** the next day.

**FR-REM-4** If still not checked out by **04:00**, the system performs **Auto Check-Out**, setting `check_out_at = 04:00` (school time) and `status = 'auto_checkout'`, and notifies the teacher.

**FR-REM-5** Reminder scheduling and auto check-out run **server-side** via Supabase Edge Functions on a cron schedule (client push notifications are the delivery channel, not the trigger authority).

### 6.6 GPS Validation

**FR-GPS-1** Each school stores latitude, longitude, and `allowed_radius_m` (default 1000).

**FR-GPS-2** Distance is computed (Haversine) between the device location and the school.

**FR-GPS-3** Distance ≤ 1000m → check-in may proceed. Distance > 1000m → check-in is blocked, face verification is not opened, and the server rejects submission with `OUT_OF_RANGE`; no attendance row is created.

**FR-GPS-4** The app must show live distance and a clear in/out-of-range indicator before submission.

### 6.7 Face Verification

**FR-FACE-1** Before an attendance event (check-in and check-out) is submitted, the teacher must complete face verification.

**FR-FACE-2** MVP uses **Google ML Kit Face Detection** to confirm a single, present, live-appearing face (eyes open, reasonable head angle, optional smile/blink liveness prompt).

**FR-FACE-3** A face capture image is uploaded to Storage and referenced on the attendance record as evidence.

**FR-FACE-4** The design must allow swapping the detection layer for full biometric face *recognition* without changing the attendance schema.

#### 6.7.1 Face Verification Detailed Flow

1. **Initialize camera** (front-facing) after confirming camera permission; if denied, show explainer + Settings deep link and abort the attendance attempt.
2. **Stream frames to ML Kit Face Detection** configured for: at most/at least one face, classification enabled (eyes open, smiling probabilities), and tracking.
3. **Guidance loop:** the `FaceOverlay` guides the teacher to center their face in the oval. The UI rejects and explains when: no face detected, more than one face, face too small/far, poor lighting, or extreme head angle.
4. **Liveness prompt (MVP):** prompt a simple gesture (blink or smile) and confirm via the classification probabilities crossing a threshold across consecutive frames. This provides lightweight anti-spoofing without a full biometric stack.
5. **Capture:** on a stable, single, live face, capture a still frame, downscale/compress to a small JPEG, and hold it in memory.
6. **Upload:** upload to `attendance-photos/{teacher_id}/{date}/{checkin|checkout}.jpg`; on success, pass the storage path back to the attendance submission. Upload failure aborts the attempt (evidence is mandatory) with a retry option.
7. **Return control** to the check-in/out flow with the photo path; the attendance write proceeds.

#### 6.7.2 Face Detection Thresholds (tunable)

| Parameter | MVP value | Purpose |
|---|---|---|
| Faces required | exactly 1 | reject empty/multi-face frames |
| Min face size (fraction of frame) | ~0.15 | ensure proximity |
| Head angle (yaw/pitch) tolerance | ±15° | frontal capture |
| Eyes-open probability | ≥ 0.6 | liveness/quality |
| Liveness gesture | blink or smile | anti-spoof |

These thresholds are configuration, not hardcoded magic numbers, so QA can tune them without code churn, and the entire detection module can later be replaced by recognition while the attendance schema (a photo URL + a boolean-passed gate) is unchanged.

### 6.8 Attendance History

**FR-HIST-1** Teacher can view attendance across Daily, Weekly, Monthly, and Yearly ranges.

**FR-HIST-2** History supports filtering (by status) and search (by date).

**FR-HIST-3** Tapping a record opens Attendance Detail.

### 6.9 Attendance Detail

**FR-DET-1** Show date, check-in time, check-out time, attendance status, late status, GPS coordinates, distance, attendance photo, working duration, and location validation status.

### 6.10 Notifications

**FR-NOTIF-1** Generate notifications for: Attendance Success, Late Attendance, Outside Allowed Radius, Check-Out Reminder, Auto Check-Out, System Announcement.

**FR-NOTIF-2** Maintain notification history with read/unread status and mark-as-read.

#### 6.10.1 Notification Content Specification

| Type | Trigger | Title | Body (example) | Deep link |
|---|---|---|---|---|
| `attendance_success` | valid check-in | "Checked in" | "You checked in at 06:52. Have a great day!" | attendance detail |
| `late_attendance` | check-in > 07:15 | "Late check-in" | "You checked in at 07:22 and were marked late." | attendance detail |
| `outside_radius` | out-of-range attempt | "Outside school area" | "Your check-in was recorded outside the allowed area and won't count." | attendance detail |
| `checkout_reminder` | 20:00→04:00 / 15 min | "Don't forget to check out" | "You haven't checked out yet. Tap to check out." | check-out |
| `auto_checkout` | 04:00 closure | "Auto check-out applied" | "You were automatically checked out at 04:00." | attendance detail |
| `system_announcement` | admin broadcast | (admin-set) | (admin-set) | none / announcement |

Notifications are inserted into the `notifications` table (source of truth for the in-app feed) and, in a future phase, mirrored to APNs push. The in-app badge count derives from `is_read = false` for the current user.

### 6.11 User Profile

**FR-PROF-1** Show profile picture, full name, NIP, phone, email, school, position.

**FR-PROF-2** Edit profile (name, phone, photo, position where permitted).

**FR-PROF-3** Change password.

**FR-PROF-4** Logout.

### 6.12 Admin

**FR-ADM-1** Dashboard with today's headline stats.
**FR-ADM-2** Attendance statistics (present/late/absent/auto check-out).
**FR-ADM-3** Today's attendance list (realtime).
**FR-ADM-4** Teacher list with search/filter.
**FR-ADM-5** Attendance recap over a date range.
**FR-ADM-6** Attendance detail (per record, with evidence).
**FR-ADM-7** Teacher detail (profile + history + stats).
**FR-ADM-8** Monthly statistics and charts.
**FR-ADM-9** Search and filter across the above.
**FR-ADM-10** Export-ready design (future export).

### 6.13 Data Contracts (client ↔ Supabase)

These describe the shapes exchanged so a coding agent can implement repositories directly.

**Submit check-in (RPC or insert + trigger derivation).** Client sends: `teacher_id`, `school_id`, `attendance_date` (school-tz today), `check_in_at` (client time, advisory), `check_in_lat`, `check_in_lng`, `distance_m`, `check_in_photo_url`. Server derives and overwrites: `status`, `is_late`, `processing_status` using server time and the school geofence. Returns the persisted row.

**Submit check-out (update).** Client sends: attendance `id`, `check_out_at` (advisory), `check_out_lat`, `check_out_lng`, `check_out_photo_url`. Server sets `status='checked_out'`, computes `working_duration_min`. Returns the updated row.

**Get today status.** Query `attendance` where `teacher_id = auth.uid()` and `attendance_date = today` → 0 or 1 row.

**Get history (range).** Query `attendance` where `teacher_id = auth.uid()` and `attendance_date` between range bounds, ordered desc, paginated.

**Notifications feed.** Query `notifications` where `user_id = auth.uid()` ordered by `created_at` desc; realtime subscribe for inserts; update `is_read` on tap.

**Admin today.** Query `attendance` joined to `profiles` where `school_id = <admin school>` and `attendance_date = today`; realtime subscribe filtered by `school_id`.

**Admin recap.** Aggregate `attendance` grouped by `teacher_id` over a date range with counts by `status` and `processing_status`; absent = working days in range with no valid row.


---

## 7. Business Rules

Business rules are the authoritative logic. Where correctness or trust matters, they are evaluated **server-side** (RLS, `CHECK` constraints, triggers, or Edge Functions). The client mirrors them for UX but is never the source of truth.

### 7.1 Time Windows (school timezone)

| Rule | Value | Enforcement |
|---|---|---|
| BR-1 Earliest check-in | 06:00 | Client disables; server validates |
| BR-2 On-time threshold | ≤ 07:15 → `present` | Server derives status |
| BR-3 Late threshold | > 07:15 → `late` (accepted) | Server derives status |
| BR-4 Earliest check-out | 16:00 | Client disables; server validates |
| BR-5 Check-out maximum | none | — |
| BR-6 Reminder start | 20:00 (if not checked out) | Edge Function cron |
| BR-7 Reminder interval | every 15 min | Edge Function cron |
| BR-8 Reminder stop | 04:00 | Edge Function cron |
| BR-9 Auto check-out | 04:00 if still open | Edge Function cron |

### 7.2 Attendance Status Model

- **BR-10 `present`** — checked in ≤ 07:15, location valid.
- **BR-11 `late`** — checked in > 07:15, location valid.
- **BR-12 `checked_out`** — a check-out has been recorded (retains late flag if applicable).
- **BR-13 `auto_checkout`** — system closed the record at 04:00.
- **BR-14 `failed_location`** (legacy processing status) — retained only for historical rows; new out-of-range check-ins are rejected with `OUT_OF_RANGE` and no row is created.
- **BR-15 `absent`** — derived by admin views for teachers with no valid record on a working day.

> `status` (attendance lifecycle) and `processing_status` (validation outcome) are distinct fields. A record can be `late` in status yet `valid` in processing, or saved with `failed_location` processing regardless of time.

### 7.3 Validation Rules

- **BR-16 Location validity (fail-closed).** `distance_m ≤ 1000` ⇒ check-in may proceed. `distance_m > 1000` ⇒ check-in is rejected with `OUT_OF_RANGE` (no row created). The client gates the same threshold before face verification, and the server re-enforces it in `rpc_submit_check_in`.
- **BR-17 Face requirement.** No attendance event is accepted without a successful face-detection result and an uploaded face image reference.
- **BR-18 Duplicate prevention.** At most one check-in per teacher per calendar day; enforced by a unique index on `(teacher_id, attendance_date)`.
- **BR-19 Daily limit.** One attendance row per teacher per day; check-out updates that row rather than creating a new one.
- **BR-20 Check-out precondition.** Check-out requires an existing same-day check-in.
- **BR-21 Working duration.** `working_duration = check_out_at − check_in_at`; stored on check-out (and on auto check-out).
- **BR-22 Eligibility.** Attendance is only valid on non-holiday working days (holidays from `holidays` table); on holidays, check-in is blocked with an explanatory message (configurable).

### 7.4 Authorization Rules

- **BR-23 Role source.** Authorization is derived from `profiles.role`, never hardcoded credentials.
- **BR-24 Teacher isolation.** A teacher may read/write only their own `profiles`, `attendance`, and `notifications` rows (RLS).
- **BR-25 Admin visibility.** An admin may read all `profiles` and `attendance` for their school (RLS); admin write scope in MVP is limited to their own profile.
- **BR-26 Server authority.** Time and geofence checks are re-validated server-side; a manipulated client clock or spoofed status cannot produce a valid record.

### 7.5 Notification Scheduling Rules

- **BR-27** On successful check-in: emit `attendance_success` (and `late_attendance` if late).
**BR-28 (legacy)** On historical `failed_location` rows: emit `outside_radius`. New check-ins never reach `failed_location` (see BR-16).
- **BR-29** After 20:00 without check-out: emit `checkout_reminder` every 15 min until 04:00.
- **BR-30** On auto check-out: emit `auto_checkout`.
- **BR-31** Admin broadcasts: `system_announcement`.

### 7.6 Business Rule Narratives

**Why two status fields (legacy note).** A common mistake in attendance systems is collapsing "was the teacher on time?" and "was the attendance valid?" into one field. Go Attendance separates the *lifecycle* status (`present` → `late` → `checked_out` → `auto_checkout`) from the *validation* outcome (`valid` / `failed_location`). With the fail-closed geofence rule (BR-16), new rows are always `valid` in processing and `present`/`late` in status; `failed_location` is retained only for historical audit data.

**Why late attendance is still accepted.** Rejecting a late check-in outright would push teachers to not record attendance at all, destroying the dataset's completeness. Instead the system records the truth — the teacher arrived, but late — and flags it. Completeness beats punishment; the `late` flag preserves the fact for reporting while still crediting presence.

**Why out-of-range attempts are rejected.** With BR-16 (fail-closed geofence), the client gate and the `rpc_submit_check_in` raise `OUT_OF_RANGE` before any row is created, so an out-of-range attempt leaves no attendance record. The teacher is shown "Anda berada di luar jangkauan, mohon coba lagi" and asked to retry from inside the school boundary.

**Why auto check-out exists.** Human forgetfulness is guaranteed. Without a safety net, a single forgotten check-out produces an open-ended record and a meaningless working duration. Auto check-out at 04:00 bounds the record deterministically, marks it distinctly so it is never confused with a genuine check-out, and notifies the teacher so they are aware.

**Why the server owns time and geofence decisions.** The device clock and GPS can be manipulated. Any status that could be gamed — on-time vs. late, in-range vs. out-of-range — is therefore re-derived on the server using server time and the stored school geofence. The client computes the same values for a responsive UI, but the persisted, authoritative values come from the database trigger / Edge Function. This is the single most important integrity property of the system.

**Why one row per teacher per day.** Attendance is conceptually a daily record that is opened at check-in and closed at check-out. Modeling it as one mutable row (rather than separate in/out events) makes duplicate prevention a one-line unique index, makes working-duration a single subtraction, and makes "today's status" a single-row lookup. The unique index `(teacher_id, attendance_date)` is the backbone of duplicate and daily-limit enforcement.

### 7.7 Attendance State Machine

```
            (no row)
               │  check-in ≤ 07:15, in range
               ▼
           [ present ] ───────────┐
               │                  │ check-out ≥ 16:00
   check-in > 07:15, in range     ▼
               ▼             [ checked_out ]
            [ late ] ─────────────┘
               │
               │ 04:00, still open
               ▼
        [ auto_checkout ]

  processing_status is set independently at check-in:
     in range  → valid
     out range → blocked (no row)
```

Transitions are one-directional within a day. A record cannot move from `checked_out` back to an open state. `auto_checkout` is reachable only from an open (`present`/`late`) record via the scheduler.

### 7.8 Validation Decision Table (Check-In)

| Server time | In geofence | Face OK | Result |
|---|---|---|---|
| < 06:00 | any | any | Blocked (too early) |
| 06:00–07:15 | yes | yes | `present`, `valid` |
| 06:00–07:15 | no | yes | Blocked (`OUT_OF_RANGE`) |
| > 07:15 | yes | yes | `late`, `valid` |
| > 07:15 | no | yes | Blocked (`OUT_OF_RANGE`) |
| any (≥06:00) | any | no | Blocked (face required) |
| holiday | any | any | Blocked (configurable) |
| duplicate today | any | any | Blocked (already checked in) |

### 7.9 Validation Decision Table (Check-Out)

| Server time | Same-day check-in | Face OK | Result |
|---|---|---|---|
| < 16:00 | any | any | Button disabled |
| ≥ 16:00 | no | any | Blocked (no check-in) |
| ≥ 16:00 | yes | no | Blocked (face required) |
| ≥ 16:00 | yes | yes | `checked_out`, duration computed |


---

## 8. User Flows

### 8.1 First Launch & Onboarding

```
App Open → Splash → (session?) 
   ├─ No session → Login
   │     ├─ Login success → route by role
   │     └─ Register → verify email → Login
   └─ Valid session → route by role (Teacher Home / Admin Dashboard)
```

### 8.2 Check-In Flow (happy path)

```
Home → tap "Check In"
  → acquire GPS (permission gate)
  → compute distance to school
      ├─ in range (≤ 1000m) → proceed
      └─ out of range (> 1000m) → block, show "Anda berada di luar jangkauan, mohon coba lagi"
  → time gate (≥ 06:00?) 
      ├─ before 06:00 → block with message
      └─ ok → Face Verification
              → ML Kit detects single live face → capture photo
              → upload photo to Storage
              → submit attendance (server derives status: present/late; processing_status)
              → success screen + notification
```

### 8.3 Check-Out Flow

```
Home → tap "Check Out"
  → time gate (≥ 16:00?)
      ├─ before 16:00 → button disabled (reason shown)
      └─ ok → precondition (same-day check-in exists?)
              ├─ no → block
              └─ yes → Face Verification → capture → upload
                     → update attendance row (check_out_at, working_duration, status=checked_out)
                     → success + notification
```

### 8.4 Auto Check-Out (server)

```
Cron (Edge Function) runs 20:00 → 04:00 every 15 min
  → find open records (checked in, not checked out)
      → send checkout_reminder
  → at 04:00: for still-open records
      → set check_out_at = 04:00, status = auto_checkout, compute duration
      → send auto_checkout notification
```

### 8.5 Forgot Password

```
Login → Forgot Password → enter email → Supabase sends recovery email
  → user opens deep link → set new password → return to Login
```

---

## 9. Navigation Flow

### 9.1 Teacher Navigation (bottom tab)

```
[ Home ] [ History ] [ Notifications ] [ Profile ]
   │          │             │              │
   │          │             │              └─ Edit Profile / Change Password / Logout
   │          │             └─ Notification Detail
   │          └─ Attendance Detail
   └─ Check In / Check Out (modal flow) → Face Verification → Success
```

### 9.2 Admin Navigation (bottom tab)

```
[ Dashboard ] [ Today ] [ Teachers ] [ Recap ] [ Profile ]
     │            │          │           │          │
     │            │          │           │          └─ Logout
     │            │          │           └─ Attendance Detail
     │            │          └─ Teacher Detail → history + stats
     │            └─ Attendance Detail (per teacher, today)
     └─ Statistics / Charts / Monthly
```

### 9.3 Route Table

| Route | Screen | Guard |
|---|---|---|
| `/splash` | Splash | none |
| `/login` | Login | unauthenticated |
| `/register` | Register | unauthenticated |
| `/forgot` | Forgot Password | unauthenticated |
| `/home` | Teacher Home | role=teacher |
| `/checkin` | Check-In flow | role=teacher |
| `/checkout` | Check-Out flow | role=teacher |
| `/face` | Face Verification | authenticated |
| `/history` | Attendance History | role=teacher |
| `/attendance/:id` | Attendance Detail | owner or admin |
| `/notifications` | Notifications | authenticated |
| `/profile` | Profile | authenticated |
| `/profile/edit` | Edit Profile | authenticated |
| `/profile/password` | Change Password | authenticated |
| `/admin` | Admin Dashboard | role=admin |
| `/admin/today` | Today's Attendance | role=admin |
| `/admin/teachers` | Teacher List | role=admin |
| `/admin/teacher/:id` | Teacher Detail | role=admin |
| `/admin/recap` | Attendance Recap | role=admin |
| `/admin/stats` | Monthly Statistics | role=admin |

---

## 10. Screen Specifications

Each screen below specifies **Purpose, Components, Buttons, Inputs, Validation, Empty State, Loading State, Success State, Error State, Navigation, and UX Notes.**

### 10.1 Splash Screen

- **Purpose:** Brand moment while restoring session and resolving initial route.
- **Components:** Logo, app name, subtle progress indicator.
- **Buttons:** none.
- **Inputs:** none.
- **Validation:** none.
- **Empty State:** n/a.
- **Loading State:** indeterminate spinner ≤ 2s target.
- **Success State:** navigate to Home/Admin/Login.
- **Error State:** if session refresh fails → route to Login.
- **Navigation:** auto.
- **UX Notes:** Never block > 3s; timeout → Login.

### 10.2 Login

- **Purpose:** Authenticate an existing user.
- **Components:** Email field, password field (show/hide), "Forgot password?" link, "Register" link, primary Login button.
- **Buttons:** Login (primary), Forgot Password (text), Register (text).
- **Inputs:** email (required, email format), password (required, min 8).
- **Validation:** inline errors; disable Login until valid.
- **Empty State:** n/a.
- **Loading State:** button spinner; fields disabled.
- **Success State:** route by role.
- **Error State:** invalid credentials → inline banner; network error → retry toast.
- **Navigation:** → Home/Admin; → Register; → Forgot.
- **UX Notes:** Autofill/Keychain supported; keyboard "done" submits.

### 10.3 Register

- **Purpose:** Create a teacher account.
- **Components:** Full name, email, password, confirm password, NIP, phone, school dropdown, Register button.
- **Buttons:** Register (primary), back to Login.
- **Inputs:** name (required), email (required/format), password (min 8, strength hint), confirm (must match), NIP (required, numeric), phone (required, phone format), school (required select).
- **Validation:** field-level + form-level; block submit until valid.
- **Empty State:** n/a.
- **Loading State:** button spinner.
- **Success State:** "Verify your email" screen/toast → Login.
- **Error State:** email already used → inline; network → toast.
- **Navigation:** → Login.
- **UX Notes:** School list loaded from `schools`; searchable if long.

### 10.4 Forgot Password

- **Purpose:** Trigger password recovery.
- **Components:** Email field, Send button, back link.
- **Inputs:** email (required/format).
- **Validation:** valid email required.
- **States:** loading spinner; success = "Check your email" confirmation; error = toast.
- **Navigation:** → Login.
- **UX Notes:** Do not reveal whether an email exists (privacy); generic success copy.

### 10.5 Teacher Home / Dashboard

- **Purpose:** Daily hub: status, time, GPS, quick actions.
- **Components:** Greeting + name; date; **realtime clock**; today's status card; GPS status + **distance-to-school** meter; monthly summary chips (present/late/auto); primary Check-In/Check-Out button (state-aware); quick menu grid; notifications preview.
- **Buttons:** Check In (enabled 06:00+, in-range preferred), Check Out (enabled 16:00+ and after check-in), menu items.
- **Inputs:** none direct.
- **Validation:** button enable/disable per BR-1..BR-5, BR-20.
- **Empty State:** "No attendance yet today" status.
- **Loading State:** skeleton cards; GPS "Acquiring…".
- **Success State:** status updates immediately post check-in/out.
- **Error State:** GPS denied/disabled banner with "Enable" CTA; offline banner.
- **Navigation:** → Check-In/Out flow, History, Notifications, Profile.
- **UX Notes:** Clock ticks every second; distance updates on location stream; clear color coding (green in-range, amber out-of-range).

### 10.6 Check-In Flow

- **Purpose:** Validate and record check-in.
- **Components:** Map/mini-map with school geofence and user pin; distance readout; time/status hint; "Continue to Face Verification" button.
- **Buttons:** Continue (enabled per gates), Cancel.
- **Validation:** time ≥ 06:00; permissions granted; face required next.
- **Empty/Loading:** "Acquiring location…" spinner.
- **Success State:** proceeds to Face Verification then Success screen.
- **Error State:** permission denied → explainer + settings deep link; out-of-range → blocking message "Anda berada di luar jangkauan, mohon coba lagi".
- **Navigation:** → Face Verification → Success → Home.
- **UX Notes:** Show exact distance and radius; never fabricate in-range.

### 10.7 Check-Out Flow

- **Purpose:** Validate and record check-out.
- **Components:** Summary of today's check-in; time gate hint; Continue button.
- **Buttons:** Continue (enabled 16:00+), Cancel.
- **Validation:** ≥ 16:00; same-day check-in exists.
- **States:** disabled state clearly explains "Available from 16:00".
- **Navigation:** → Face Verification → Success → Home.
- **UX Notes:** Show computed working duration on success.

### 10.8 Face Verification

- **Purpose:** Confirm a live, single face before submitting attendance.
- **Components:** Camera preview, face oval guide, liveness prompt (e.g., "blink"/"smile"), capture indicator.
- **Buttons:** Retake, Confirm (auto-advance on success).
- **Validation:** exactly one face, eyes open, angle within range, optional liveness gesture; ML Kit thresholds.
- **Empty/Loading:** camera initializing spinner.
- **Success State:** captured frame + upload → return to flow.
- **Error State:** no face/multiple faces/too dark → inline guidance; camera permission denied → settings deep link.
- **Navigation:** returns success to Check-In/Out.
- **UX Notes:** Front camera; capture at good exposure; store minimal-size JPEG.

### 10.9 Attendance History

- **Purpose:** Browse past attendance.
- **Components:** Range selector (Daily/Weekly/Monthly/Yearly), status filter, search, list of records (date, status chips, in/out times), pull-to-refresh.
- **Buttons:** filter, search, record row.
- **Validation:** date range sanity.
- **Empty State:** "No records for this period."
- **Loading State:** shimmer list.
- **Error State:** retry banner.
- **Navigation:** → Attendance Detail.
- **UX Notes:** Sticky range tabs; late/auto records visually distinct.

### 10.10 Attendance Detail

- **Purpose:** Full evidence for one record.
- **Components:** Date; check-in/out times; status + late badge; GPS coordinates; distance; **attendance photo(s)**; working duration; location validation status; mini-map.
- **Buttons:** back; (admin) none extra in MVP.
- **States:** loading skeleton; error retry.
- **Navigation:** back to History (or Admin lists).
- **UX Notes:** Read-only; evidence-forward layout.

### 10.11 Notifications

- **Purpose:** List and manage notifications.
- **Components:** List with type icon, title, body, timestamp, read/unread indicator; mark-all-read; filter by type.
- **Buttons:** notification row, mark-all-read.
- **Empty State:** "You're all caught up."
- **Loading State:** shimmer.
- **Error State:** retry.
- **Navigation:** → Notification Detail (or deep link to related record).
- **UX Notes:** Unread bolded; realtime insert of new notifications.

### 10.12 Profile

- **Purpose:** View identity and account actions.
- **Components:** Avatar, full name, NIP, phone, email, school, position; Edit, Change Password, Logout.
- **Buttons:** Edit Profile, Change Password, Logout.
- **States:** loading skeleton; error retry.
- **Navigation:** → Edit Profile, → Change Password, → Login (on logout).
- **UX Notes:** Email read-only (identity); logout confirms.

### 10.13 Edit Profile

- **Purpose:** Update mutable profile fields.
- **Components:** Editable name, phone, position, avatar picker; Save.
- **Inputs:** name (required), phone (format), position (optional), photo (image).
- **Validation:** inline; disable Save until dirty & valid.
- **States:** saving spinner; success toast; error toast.
- **UX Notes:** Avatar upload to Storage; optimistic update with rollback on failure.

### 10.14 Change Password

- **Purpose:** Update password.
- **Components:** current, new, confirm fields; Save.
- **Validation:** new ≥ 8, strength, confirm matches, differs from current.
- **States:** saving; success → re-auth if required; error inline.
- **UX Notes:** Enforce Supabase password policy.

### 10.15 Cross-Screen UX Standards

**Color semantics.** Green = valid / on time / in range. Amber = late / out of range warning. Red = error / blocked. Grey = disabled / not-yet-available. These are consistent across teacher and admin surfaces so a status color always means the same thing.

**Button states.** Every primary action button exposes four visual states: enabled, disabled (with a helper line explaining *why*, e.g., "Available from 16:00"), loading (spinner, non-interactive), and success (brief confirmation before navigation). A disabled button must never be silent about the reason.

**Loading discipline.** Lists use shimmer skeletons matching final layout to avoid layout shift. Full-screen spinners are reserved for blocking operations (submitting attendance). GPS and camera initialization show inline status, not a full-screen block.

**Empty states.** Every list defines a specific empty state with an icon, a one-line explanation, and (where useful) an action. Generic "No data" is not acceptable; e.g., History empty = "No attendance recorded for this period."

**Error states.** Transient errors (network) show a retry affordance and preserve user input. Permission errors deep-link to iOS Settings. Business-rule rejections explain the rule in plain language ("You've already checked in today").

**Confirmation & destructive actions.** Logout and any future destructive admin action require confirmation. Attendance submission does not require a separate confirm step beyond the face-capture confirm, to keep the flow under the 20-second target.

**Feedback timing.** Success feedback appears within 300ms of server acknowledgment; if the operation exceeds 1s, a progress state is shown so the user is never uncertain whether the tap registered.

**Accessibility per screen.** All interactive elements carry semantic labels; status is conveyed by text/icon in addition to color (never color alone); touch targets ≥ 44pt; forms support VoiceOver focus order and dynamic type.

### 10.16 Component Inventory (reusable widgets)

To keep the UI consistent and reduce build effort, the following shared widgets are specified in `lib/shared`:

- `PrimaryButton` (enabled/disabled/loading/success states, with reason line).
- `StatusChip` (maps attendance status/processing status → label + color).
- `GpsIndicator` (Acquiring/Ready/Denied/Disabled + distance readout).
- `RealtimeClock` (ticking `Text`, school-tz aware).
- `AttendanceCard` (today's status summary).
- `HistoryListItem` (date, chips, in/out times).
- `EmptyState` (icon, message, optional action).
- `ErrorRetry` (message + retry callback).
- `FaceOverlay` (camera guide oval + liveness prompt).
- `MiniMap` (school geofence + user pin).
- `StatCard` (admin headline metric).
- `ChartPanel` (wraps `fl_chart` bar/line/pie).


---

## 11. Admin Module Specifications

### 11.1 Admin Dashboard

- **Purpose:** At-a-glance daily posture.
- **Components:** Headline cards (present today, late today, not checked out, auto check-out); mini trend chart; realtime "recent check-ins" feed.
- **States:** skeletons; empty ("No data yet today"); error retry.
- **UX Notes:** Realtime subscription to today's `attendance`.

### 11.2 Today's Attendance

- **Purpose:** Live list of every teacher's status today.
- **Components:** List (teacher, status chip, check-in time, distance/validity), search, filter (present/late/absent/auto/failed_location).
- **Navigation:** → Attendance Detail.
- **UX Notes:** Realtime updates as teachers check in/out.

### 11.3 Teacher List

- **Purpose:** Directory of teachers.
- **Components:** Search, list (avatar, name, NIP, position), pagination/infinite scroll.
- **Navigation:** → Teacher Detail.

### 11.4 Teacher Detail

- **Purpose:** One teacher's profile + attendance.
- **Components:** Profile header; per-month stats; history list; charts.
- **Navigation:** → Attendance Detail.

### 11.5 Attendance Recap

- **Purpose:** Range-based aggregation.
- **Components:** Date-range picker; per-teacher totals (present/late/auto/absent); filter/search; export-ready layout (future).
- **States:** loading; empty; error.

### 11.6 Monthly Statistics & Charts

- **Purpose:** Trends and distributions.
- **Components:** Bar/line charts (attendance over month), status distribution pie, late-rate trend.
- **UX Notes:** Charts render from aggregated queries; export-ready design reserved for future.

### 11.7 Admin Search & Filter

- Global search by teacher name/NIP; filters by status, date, validity across lists.

### 11.8 Admin Screen States (per screen)

Each admin screen implements the standard four states:

- **Dashboard** — Loading: stat-card skeletons + chart placeholder. Empty: "No attendance recorded yet today." Error: retry banner keeping any cached headline numbers. Success: live cards + trend.
- **Today's Attendance** — Loading: shimmer rows. Empty: "No teachers have checked in yet." Error: retry. Success: realtime list; new rows animate in.
- **Teacher List** — Loading: shimmer. Empty: "No teachers found" (also for empty search). Error: retry. Success: paginated directory.
- **Teacher Detail** — Loading: header + list skeleton. Empty: "No attendance in the selected period." Error: retry. Success: profile + stats + history.
- **Attendance Recap** — Loading: table skeleton. Empty: "No records in this range." Error: retry. Success: per-teacher totals; export control present but disabled (future) with tooltip.
- **Monthly Statistics** — Loading: chart placeholders. Empty: "Not enough data to chart." Error: retry. Success: rendered charts.

### 11.9 Admin Data Integrity Notes

Admin views are strictly read-only in MVP; no admin action mutates a teacher's attendance record. "Absent" is a *derived* label (a working day with no valid attendance row), never a stored status, so it is always computed against `holidays` and the date range at query time. This prevents stale absent flags and keeps the record set append-only from the admin's perspective.


---

## 12. Database Design

All tables live in the `public` schema (unless noted). Timestamps are `timestamptz` in UTC; time-window rules are evaluated against the school's timezone. Primary keys are `uuid` (`gen_random_uuid()`), except join/log tables where noted.

### 12.1 Entity Relationship Overview

```
schools 1───∞ profiles 1───∞ attendance
   │                 │             
   │                 └───∞ notifications
   └───∞ holidays (per school)
profiles 1───∞ leave_requests (optional)
```

- A **school** has many **profiles** (teachers/admins) and many **holidays**.
- A **profile** has many **attendance** rows and many **notifications**.
- **attendance** has a unique `(teacher_id, attendance_date)` constraint (one row per day).

### 12.2 Table: `schools`

**Purpose:** Store each school's identity, geofence, and timezone.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | `gen_random_uuid()` |
| `name` | `text` NOT NULL | |
| `address` | `text` | |
| `latitude` | `double precision` NOT NULL | geofence center |
| `longitude` | `double precision` NOT NULL | geofence center |
| `allowed_radius_m` | `integer` NOT NULL DEFAULT 1000 | geofence radius |
| `timezone` | `text` NOT NULL DEFAULT 'Asia/Jakarta' | IANA tz |
| `checkin_start` | `time` NOT NULL DEFAULT '06:00' | |
| `ontime_threshold` | `time` NOT NULL DEFAULT '07:15' | |
| `checkout_start` | `time` NOT NULL DEFAULT '16:00' | |
| `created_at` | `timestamptz` DEFAULT now() | |
| `updated_at` | `timestamptz` DEFAULT now() | |

- **PK:** `id`. **Indexes:** `idx_schools_name`.
- **Relationships:** referenced by `profiles.school_id`, `holidays.school_id`.

### 12.3 Table: `profiles`

**Purpose:** Application user profile, linked 1:1 to Supabase Auth user; holds role.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | equals `auth.users.id` |
| `school_id` | `uuid` FK → schools(id) | NOT NULL |
| `role` | `text` NOT NULL DEFAULT 'teacher' | CHECK in ('teacher','admin') |
| `full_name` | `text` NOT NULL | |
| `nip` | `text` UNIQUE | teacher ID number |
| `phone` | `text` | |
| `email` | `text` NOT NULL | mirrors auth email |
| `position` | `text` | e.g., "Guru Kelas" |
| `avatar_url` | `text` | Storage path |
| `is_active` | `boolean` DEFAULT true | |
| `created_at` | `timestamptz` DEFAULT now() | |
| `updated_at` | `timestamptz` DEFAULT now() | |

- **PK:** `id` (also FK → `auth.users.id`, `ON DELETE CASCADE`).
- **FK:** `school_id` → `schools(id)`.
- **Indexes:** `idx_profiles_school`, `idx_profiles_role`, unique `nip`.

### 12.4 Table: `attendance`

**Purpose:** One row per teacher per day; records check-in/out, status, evidence, and validation outcome.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `teacher_id` | `uuid` FK → profiles(id) | NOT NULL |
| `school_id` | `uuid` FK → schools(id) | NOT NULL (denormalized for RLS/perf) |
| `attendance_date` | `date` NOT NULL | school-tz calendar date |
| `check_in_at` | `timestamptz` | |
| `check_out_at` | `timestamptz` | |
| `status` | `text` NOT NULL DEFAULT 'present' | CHECK in ('present','late','checked_out','auto_checkout') |
| `is_late` | `boolean` DEFAULT false | |
| `processing_status` | `text` NOT NULL DEFAULT 'valid' | CHECK in ('valid','failed_location') |
| `check_in_lat` | `double precision` | |
| `check_in_lng` | `double precision` | |
| `check_out_lat` | `double precision` | |
| `check_out_lng` | `double precision` | |
| `distance_m` | `integer` | distance at check-in |
| `check_in_photo_url` | `text` | Storage path |
| `check_out_photo_url` | `text` | Storage path |
| `working_duration_min` | `integer` | computed on check-out |
| `created_at` | `timestamptz` DEFAULT now() | |
| `updated_at` | `timestamptz` DEFAULT now() | |

- **PK:** `id`.
- **FK:** `teacher_id` → `profiles(id)` `ON DELETE CASCADE`; `school_id` → `schools(id)`.
- **Unique:** `uq_attendance_teacher_date (teacher_id, attendance_date)` — enforces BR-18/BR-19.
- **Indexes:** `idx_attendance_date`, `idx_attendance_school_date`, `idx_attendance_teacher_date`, `idx_attendance_status`.

### 12.5 Table: `notifications`

**Purpose:** Per-user notification feed with type and read status.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `user_id` | `uuid` FK → profiles(id) | NOT NULL |
| `type` | `text` NOT NULL | CHECK in ('attendance_success','late_attendance','outside_radius','checkout_reminder','auto_checkout','system_announcement') |
| `title` | `text` NOT NULL | |
| `body` | `text` | |
| `related_attendance_id` | `uuid` FK → attendance(id) | nullable |
| `is_read` | `boolean` DEFAULT false | |
| `created_at` | `timestamptz` DEFAULT now() | |

- **PK:** `id`. **FK:** `user_id` → `profiles(id)` cascade; `related_attendance_id` → `attendance(id)` set null.
- **Indexes:** `idx_notifications_user_read (user_id, is_read)`, `idx_notifications_created`.

### 12.6 Table: `holidays`

**Purpose:** Non-working days per school; used for eligibility (BR-22) and absent derivation.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `school_id` | `uuid` FK → schools(id) | NOT NULL |
| `holiday_date` | `date` NOT NULL | |
| `description` | `text` | |
| `created_at` | `timestamptz` DEFAULT now() | |

- **Unique:** `(school_id, holiday_date)`. **Index:** `idx_holidays_school_date`.

### 12.7 Table: `leave_requests` (optional / future-ready)

**Purpose:** Teacher leave/permission requests; not fully wired in MVP but schema reserved.

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | |
| `teacher_id` | `uuid` FK → profiles(id) | NOT NULL |
| `type` | `text` NOT NULL | CHECK in ('sick','permission','other') |
| `start_date` | `date` NOT NULL | |
| `end_date` | `date` NOT NULL | |
| `reason` | `text` | |
| `status` | `text` DEFAULT 'pending' | CHECK in ('pending','approved','rejected') |
| `reviewed_by` | `uuid` FK → profiles(id) | nullable |
| `created_at` | `timestamptz` DEFAULT now() | |

- **Indexes:** `idx_leave_teacher`, `idx_leave_status`.

### 12.8 Triggers & Derived Logic

- **`set_updated_at`** — BEFORE UPDATE trigger on tables with `updated_at`.
- **`derive_attendance_status`** — BEFORE INSERT/UPDATE on `attendance`: sets `is_late`, `status`, and `processing_status` from server time, school thresholds, and `distance_m` (do not trust client-supplied status).
- **`compute_working_duration`** — on `check_out_at` set, compute `working_duration_min`.

---

## 13. Supabase Architecture

### 13.1 Components

- **Supabase Auth** — email/password identity; recovery; session/refresh tokens. `profiles.id = auth.users.id`.
- **PostgreSQL** — all relational data; RLS enforced.
- **Storage** — buckets for attendance photos and avatars.
- **Realtime** — live subscriptions for admin dashboard (`attendance`) and notifications.
- **Edge Functions** — scheduled reminder/auto-checkout, and any privileged server logic (e.g., status re-validation, broadcasts).

### 13.2 Authentication Flow

```
Register → auth.signUp(email,password) → email verification
        → DB trigger/handler creates profiles row (role='teacher', school_id)
Login   → auth.signInWithPassword → session (access+refresh)
        → tokens stored in iOS Keychain (flutter_secure_storage)
Restore → on cold start, Supabase client restores + refreshes session
Logout  → auth.signOut → clear Keychain + local caches
```

### 13.3 Authorization Flow (RLS)

Enable RLS on `profiles`, `attendance`, `notifications`, `holidays`, `leave_requests`.

Helper (security definer) to read current role/school:

```sql
create or replace function public.current_profile()
returns public.profiles language sql stable security definer as $$
  select * from public.profiles where id = auth.uid();
$$;
```

**`profiles` policies**

```sql
-- read own; admins read same-school
create policy profiles_select on public.profiles for select using (
  id = auth.uid()
  or exists (select 1 from public.profiles me
             where me.id = auth.uid() and me.role='admin'
               and me.school_id = profiles.school_id)
);
-- update own only
create policy profiles_update on public.profiles for update using (id = auth.uid());
```

**`attendance` policies**

```sql
-- teacher: own rows; admin: same-school rows
create policy attendance_select on public.attendance for select using (
  teacher_id = auth.uid()
  or exists (select 1 from public.profiles me
             where me.id = auth.uid() and me.role='admin'
               and me.school_id = attendance.school_id)
);
-- teacher inserts/updates only own rows
create policy attendance_insert on public.attendance for insert with check (teacher_id = auth.uid());
create policy attendance_update on public.attendance for update using (teacher_id = auth.uid());
```

**`notifications` policies** — user reads/updates only own (`user_id = auth.uid()`); inserts via service role (Edge Functions) or self.

### 13.4 Storage Bucket Design

| Bucket | Visibility | Path convention | Notes |
|---|---|---|---|
| `attendance-photos` | private | `{teacher_id}/{attendance_date}/{checkin|checkout}.jpg` | signed URLs for viewing |
| `avatars` | private (or public-read) | `{user_id}/avatar.jpg` | |

- Storage RLS: teachers write only under their own `{teacher_id}` prefix; admins get read via signed URLs generated by an Edge Function or policy.

### 13.5 Edge Functions

| Function | Trigger | Responsibility |
|---|---|---|
| `attendance-scheduler` | Cron (every 15 min, 20:00–04:00) | Send `checkout_reminder`; at 04:00 perform auto check-out + `auto_checkout` notification. |
| `validate-attendance` | RPC on submit (optional) | Re-derive status/geofence server-side; authoritative time. |
| `broadcast-announcement` | Admin RPC | Insert `system_announcement` notifications. |
| `sign-photo-url` | RPC | Return signed URLs for evidence to authorized admins. |

### 13.6 Realtime

- Admin dashboard subscribes to `attendance` (filtered by `school_id`, `attendance_date = today`).
- Each user subscribes to their `notifications` (filtered `user_id`).

### 13.7 Attendance Scheduler (Edge Function pseudocode)

```
// runs every 15 minutes; for each school evaluate in school timezone
for each school S:
  nowLocal = now() in S.timezone
  todayKey = attendance_date for the "attendance day" (handles the 20:00→04:00 overnight window)

  // 1) reminders between 20:00 and 04:00
  if 20:00 <= nowLocal or nowLocal < 04:00:
    openRows = attendance where school_id=S.id
               and check_in_at is not null
               and check_out_at is null
               and status in ('present','late')
    for row in openRows:
      insert notification(user_id=row.teacher_id, type='checkout_reminder', ...)

  // 2) auto check-out at 04:00
  if nowLocal crosses 04:00 tick:
    for row in openRows:
      row.check_out_at = today's 04:00 in S.timezone (as timestamptz)
      row.status = 'auto_checkout'
      row.working_duration_min = minutes(row.check_out_at - row.check_in_at)
      insert notification(user_id=row.teacher_id, type='auto_checkout', ...)
```

The function runs with the service role so it can write notifications and close records across users; it is the only path with cross-user write authority, and it is idempotent (re-running at the same tick must not duplicate closures or reminders — guard with a "last reminded at" check or a dedupe on `(user_id, type, day)`).

### 13.8 Authentication Sequence (detailed)

```
Client                     Supabase Auth              Postgres
  │  signUp(email,pw,meta) ──────►                      │
  │                          creates auth.users ───────►│ trigger handle_new_user()
  │                                                     │ inserts profiles(role='teacher')
  │  ◄──── verification email                           │
  │  (user verifies)                                    │
  │  signInWithPassword ──────►                          │
  │  ◄──── session(access,refresh)                      │
  │  store tokens → iOS Keychain                        │
  │  select profiles where id=auth.uid() ──────────────►│ (RLS: own row)
  │  route by role                                      │
```

### 13.9 Environment & Configuration

- Supabase URL and anon key injected at build via `--dart-define` (never hardcoded in source).
- Service-role key used only inside Edge Functions (server), never shipped to the client.
- School seed data (coords, radius, timezone, thresholds) provisioned via migration/seed.


---

## 14. Application Architecture

### 14.1 Principles

Clean Architecture + feature-first structure. State via **Riverpod**. **Repository pattern** over a **service layer** (Supabase, location, camera/ML Kit, notifications). Dependency injection through Riverpod providers. Clear separation of **domain**, **data**, and **presentation**.

### 14.2 Folder Structure (feature-first)

```
lib/
  core/
    config/            # env, supabase init, constants
    error/             # failures, exceptions
    network/           # connectivity
    router/            # go_router config + guards
    theme/             # design tokens
    utils/             # date/tz, haversine, formatters
  services/
    supabase_service.dart
    location_service.dart
    face_service.dart          # ML Kit face detection
    notification_service.dart  # local + push
    storage_service.dart
  features/
    auth/
      data/ (datasources, models, repositories_impl)
      domain/ (entities, repositories, usecases)
      presentation/ (providers, screens, widgets)
    home/
    attendance/         # check-in/out, history, detail
    notifications/
    profile/
    admin/
  shared/               # reusable widgets
  main.dart
```

### 14.3 Layers

- **Domain:** entities (`Attendance`, `Profile`, `School`, `NotificationItem`), repository interfaces, use cases (`SubmitCheckIn`, `SubmitCheckOut`, `GetHistory`, `GetTodayStatus`, …).
- **Data:** Supabase datasources, DTO models with `fromJson/toJson`, repository implementations, local cache (offline read).
- **Presentation:** Riverpod providers/notifiers, screens, widgets; no business logic in widgets.

### 14.4 State Management (Riverpod)

- `authStateProvider` (session/role), `todayAttendanceProvider`, `locationStreamProvider`, `historyProvider(family: range)`, `notificationsProvider`, `adminDashboardProvider`.
- Async state via `AsyncValue` for loading/error/data rendering.

### 14.5 Offline Cache Strategy

- **Reads:** cache last-known today status, profile, and recent history in a local store (Isar/Drift/Hive). Show cached data with a "stale" indicator until refresh.
- **Writes (MVP):** attendance submission requires connectivity (server-authoritative validation and photo upload). If offline, block submission with a clear message and queue-for-later is a **future** enhancement (Offline Attendance Sync).
- **Connectivity:** `connectivity_plus` drives banners and gating.

### 14.6 Key Packages

`supabase_flutter`, `flutter_riverpod`, `go_router`, `geolocator`, `google_mlkit_face_detection`, `camera`, `flutter_secure_storage`, `connectivity_plus`, `flutter_local_notifications`, `intl`/`timezone`, a local DB (`isar`/`drift`/`hive`), `fl_chart` (admin charts).

### 14.7 Rationale for Architecture Choices

**Clean Architecture** isolates business rules (use cases, entities) from frameworks. Because Go Attendance's value is its rules — time windows, geofence validity, status derivation — those rules must be unit-testable without Flutter, Supabase, or a device. Use cases depend on repository *interfaces*; implementations are swapped in tests with fakes.

**Feature-first** structure keeps everything for a capability (auth, attendance, admin) co-located, so an agent can build or modify one feature without touching unrelated code. This scales better than layer-first as the app grows toward the roadmap (leave requests, shifts, multi-school).

**Riverpod** provides compile-safe dependency injection and testable, disposable state with first-class async (`AsyncValue`) for the loading/error/data trichotomy every screen needs. Providers act as the DI container: services and repositories are exposed as providers and overridden in tests.

**Repository pattern + service layer** draws a hard line between *what* the app needs (repositories, in domain terms) and *how* it is fetched (services wrapping Supabase, Geolocator, ML Kit, notifications). Swapping ML Kit detection for true face recognition later touches only `face_service.dart` and its repository impl — no domain or UI change.

**Offline read cache** exists because teachers open the app in hallways and stairwells with flaky signal; showing the last-known status instantly (marked stale) beats a spinner. Writes remain online-only in MVP precisely because the server must validate them; queuing writes is deferred to the Offline Attendance Sync roadmap item, where reconciliation with server-authoritative validation is designed deliberately rather than bolted on.

### 14.8 Error & Failure Model

Define a sealed `Failure` hierarchy in `core/error`: `NetworkFailure`, `PermissionFailure` (location/camera), `LocationFailure` (unavailable/mocked), `FaceFailure` (no/multiple face), `ValidationFailure` (business rule), `AuthFailure`, `ServerFailure`, `UnknownFailure`. Repositories catch low-level exceptions and return typed failures; presentation maps each to a specific user-facing message and recovery action (retry, open settings, etc.). No exception should reach the UI untyped, and no attendance submission should fail silently.

### 14.9 Testing Strategy

- **Unit tests** for every use case and the status-derivation logic, including boundary times (05:59/06:00, 07:15/07:16, 15:59/16:00) and geofence boundary (1000m allowed, 1001m rejected).
- **Repository tests** with fake datasources verifying mapping and failure translation.
- **Widget tests** for each screen's four states (loading/empty/success/error) and for disabled-button rules (check-out < 16:00).
- **Integration** happy-path check-in/out against a Supabase test project where feasible.


---

## 15. Security Requirements

- **SEC-1** Tokens in iOS Keychain via `flutter_secure_storage`; never plaintext.
- **SEC-2** RLS enabled on all user tables; deny-by-default; policies as in §13.3.
- **SEC-3** Role authority from `profiles.role`; no hardcoded admin credentials (BR-23).
- **SEC-4** Server-authoritative time & geofence re-validation (Edge Function / triggers) to defeat client clock/location spoofing (BR-26).
- **SEC-5** Storage buckets private; evidence accessed via signed URLs to authorized roles only.
- **SEC-6** Duplicate/daily-limit enforced by DB unique index (BR-18/19), not just UI.
- **SEC-7** Input validation client and server; parameterized queries via Supabase client.
- **SEC-8** PII minimization: store only necessary fields; face images retained per policy, in private bucket.
- **SEC-9** Least-privilege Edge Functions using service role only where required.
- **SEC-10** Enforce email verification and password policy (min length, strength).

---

## 16. Non-Functional Requirements

- **NFR-Performance:** cold start ≤ 3s to first meaningful screen; check-in flow ≤ 20s median; list scroll 60fps; queries indexed.
- **NFR-Security:** see §15; TLS everywhere (Supabase default).
- **NFR-Scalability:** stateless client; DB indexed for school/date access; pagination on lists; Realtime filtered by school.
- **NFR-Maintainability:** Clean Architecture, feature-first, ≥ 70% domain/use-case test coverage target, lints enforced.
- **NFR-Reliability:** crash-free sessions ≥ 99.5%; graceful degradation offline; retries with backoff on transient errors.
- **NFR-Offline Handling:** cached reads; explicit gating of writes when offline (MVP).
- **NFR-Error Handling:** typed failures surfaced as user-friendly messages; no silent failures; every attendance attempt persisted or clearly rejected.
- **NFR-Accessibility:** dynamic type support, sufficient contrast, semantic labels, VoiceOver-friendly controls, minimum 44pt touch targets.
- **NFR-Responsive UI:** adapt to iPhone SE → Pro Max; safe areas respected.
- **NFR-Code Quality:** `flutter analyze` clean; formatting enforced; CI running tests.

### 16.1 Measurable NFR Targets

| Category | Metric | Target |
|---|---|---|
| Performance | Cold start to first screen | ≤ 3 s |
| Performance | Check-in flow (cold) median | ≤ 20 s |
| Performance | List scroll frame rate | ≥ 58 fps |
| Performance | History query (1 month) | ≤ 500 ms server |
| Reliability | Crash-free sessions | ≥ 99.5% |
| Reliability | Attendance write success (online) | ≥ 99.9% |
| Realtime | Admin today update latency | ≤ 5 s |
| Security | Tokens at rest | Keychain only |
| Security | Cross-tenant read attempts blocked | 100% (RLS) |
| Accessibility | Min touch target | 44 pt |
| Accessibility | Dynamic type support | Up to XXL |
| Quality | `flutter analyze` issues | 0 |
| Quality | Use-case unit coverage | ≥ 70% |

### 16.2 Observability

- Client logs typed failures with context (screen, action) to a logging sink; no PII in logs.
- Edge Functions log scheduler runs, counts of reminders sent, and auto check-outs applied for auditability.
- A lightweight health check verifies Supabase connectivity on cold start and surfaces an offline banner when unreachable.


---

## 17. Edge Cases

- **EC-1 GPS unavailable/denied:** block check-in with permission explainer + settings deep link.
- **EC-2 Out-of-range check-in:** reject with `OUT_OF_RANGE`; show "Anda berada di luar jangkauan, mohon coba lagi"; create no attendance row.
- **EC-3 Mock-location / spoofing:** detect where possible (`geolocator` mocked flag); flag/deny; server re-validates.
- **EC-4 Clock manipulation:** ignore client time for status; use server time.
- **EC-5 No face / multiple faces / poor light:** block capture with guidance.
- **EC-6 Camera permission denied:** explainer + settings deep link; cannot attend.
- **EC-7 Duplicate check-in:** blocked by unique index + UI guard; friendly message.
- **EC-8 Check-out before 16:00:** button disabled with reason.
- **EC-9 Check-out without check-in:** blocked.
- **EC-10 App killed mid-flow:** no partial record; resume from Home.
- **EC-11 Offline during submit:** block with retry; no lost record (nothing written).
- **EC-12 Auto check-out already applied then teacher opens app:** show `auto_checkout` status; no manual check-out.
- **EC-13 Holiday check-in:** blocked per BR-22 (configurable).
- **EC-14 Timezone/DST:** all windows evaluated in school tz; store UTC.
- **EC-15 Photo upload fails:** retry; if unrecoverable, reject attempt (evidence required).
- **EC-16 Session expired:** silent refresh; if fails → re-login without data loss.
- **EC-17 Multiple devices:** last valid session honored; single daily record preserved by unique index.

---

## 18. Acceptance Criteria

Written in Given/When/Then. Each is testable and maps to functional requirements and business rules.

### 18.1 Authentication

**AC-AUTH-1 (Splash routing)**
- Given a valid stored session, When the app launches, Then the user is routed to Home (teacher) or Dashboard (admin) without seeing Login.
- Given no session, When the app launches, Then the user lands on Login.

**AC-AUTH-2 (Register)**
- Given valid registration fields, When the teacher submits, Then a Supabase Auth user and a `profiles` row with `role='teacher'` are created and a verification email is sent.
- Given an already-registered email, When the teacher submits, Then an inline "email already in use" error is shown and no duplicate is created.

**AC-AUTH-3 (Login)**
- Given correct credentials, When the teacher logs in, Then a session is created, tokens are stored in Keychain, and routing follows `role`.
- Given wrong credentials, When submitting, Then an inline error is shown and no session is created.

**AC-AUTH-4 (Forgot password)**
- Given any email input, When submitting, Then a generic "check your email" confirmation is shown (no account enumeration).

**AC-AUTH-5 (Logout)**
- Given a logged-in user, When they log out, Then session and secure storage are cleared and Login is shown.

### 18.2 Home Dashboard

**AC-HOME-1 (Realtime clock)**
- Given Home is visible, When one second elapses, Then the displayed time updates.

**AC-HOME-2 (GPS + distance)**
- Given location permission granted, When Home loads, Then GPS status shows Ready and live distance-to-school in meters is displayed and updates as the device moves.
- Given permission denied, When Home loads, Then a GPS banner with an Enable action is shown.

**AC-HOME-3 (Status)**
- Given no attendance today, When Home loads, Then status is "Not Checked In" and Check-In is the primary action.
- Given a completed check-out, When Home loads, Then status reflects `checked_out` with working duration.

### 18.3 Check-In

**AC-CI-1 (Time gate lower bound)**
- Given school time is before 06:00, When the teacher opens check-in, Then submission is blocked with "Check-in opens at 06:00".

**AC-CI-2 (On-time)**
- Given the teacher is in range and school time ≤ 07:15, When check-in is submitted with a valid face, Then a record is created with `status='present'`, `is_late=false`, `processing_status='valid'` and an `attendance_success` notification is sent.

**AC-CI-3 (Late)**
- Given in range and school time > 07:15, When check-in is submitted, Then `status='late'`, `is_late=true`, `processing_status='valid'`, and both `attendance_success` and `late_attendance` notifications are sent.

**AC-CI-4 (Out of range)**
- Given distance > 1000m, When the teacher attempts check-in, Then check-in is rejected with `OUT_OF_RANGE` (UI SnackBar + RPC), no row is created, and the teacher is shown "Anda berada di luar jangkauan, mohon coba lagi".

**AC-CI-5 (Face required)**
- Given no successful face detection, When the teacher attempts to submit, Then submission is blocked.

**AC-CI-6 (Duplicate)**
- Given a check-in already exists today, When the teacher attempts another, Then it is blocked (UI + DB unique index) with a clear message.

### 18.4 Check-Out

**AC-CO-1 (Time gate)**
- Given school time < 16:00, When viewing Home, Then Check-Out is disabled with "Available from 16:00".

**AC-CO-2 (Valid check-out)**
- Given a same-day check-in exists and time ≥ 16:00, When check-out is submitted with a valid face, Then `check_out_at` is set, `status='checked_out'`, and `working_duration_min` is computed and stored.

**AC-CO-3 (No check-in)**
- Given no check-in today, When the teacher attempts check-out, Then it is blocked.

### 18.5 Reminders & Auto Check-Out

**AC-REM-1 (Reminders)**
- Given a teacher checked in but not out, When school time passes 20:00, Then a `checkout_reminder` is sent, repeating every 15 minutes until 04:00.

**AC-REM-2 (Auto check-out)**
- Given still not checked out at 04:00, When the scheduler runs, Then the record is closed with `check_out_at=04:00`, `status='auto_checkout'`, duration computed, and an `auto_checkout` notification sent.

**AC-REM-3 (Server authority)**
- Given a manipulated client clock, When check-in is submitted, Then the server-derived status (from server time) is authoritative.

### 18.6 GPS Validation

**AC-GPS-1 (In range)**
- Given distance ≤ radius, When submitting, Then `processing_status='valid'`.

**AC-GPS-2 (Out of range)**
- Given distance > 1000m, When submitting, Then `rpc_submit_check_in` raises `OUT_OF_RANGE` and no row is created.

### 18.7 History & Detail

**AC-HIST-1 (Ranges)**
- Given records exist, When the teacher selects Daily/Weekly/Monthly/Yearly, Then the list reflects the chosen range.

**AC-HIST-2 (Empty)**
- Given no records in range, When viewing, Then an empty state is shown.

**AC-DET-1 (Detail evidence)**
- Given a record, When opened, Then date, in/out times, status, late flag, coordinates, distance, photo, working duration, and location validation status are shown.

### 18.8 Notifications & Profile

**AC-NOTIF-1 (Read status)**
- Given an unread notification, When the user taps it, Then it becomes read and the unread count decreases.

**AC-PROF-1 (Edit)**
- Given valid edits, When saved, Then the profile updates and a success toast appears; on failure, changes roll back.

**AC-PROF-2 (Change password)**
- Given a valid new password, When saved, Then the password updates per Supabase policy.

### 18.9 Admin

**AC-ADM-1 (Isolation)**
- Given an admin, When viewing attendance, Then only same-school records are visible (RLS).
- Given a teacher, When calling admin endpoints, Then access is denied by RLS.

**AC-ADM-2 (Realtime today)**
- Given the Today view is open, When a teacher checks in, Then the new record appears within 5 seconds.

**AC-ADM-3 (Recap)**
- Given a date range, When generating a recap, Then per-teacher totals (present/late/auto/absent) are correct.

**AC-ADM-4 (Charts)**
- Given a selected month, When viewing statistics, Then charts render from aggregated data matching the underlying records.

---

## 19. Future Roadmap

| Phase | Feature | Notes |
|---|---|---|
| P2 | QR Attendance | Scan school QR as an alternative/second factor. |
| P2 | Push Notifications | APNs via Edge Functions for reminders. |
| P2 | PDF/Excel Export | Admin recap export (design already export-ready). |
| P2 | Offline Attendance Sync | Queue writes offline; reconcile with server validation. |
| P3 | Multiple Schools | Teacher assigned to many schools; per-school geofence. |
| P3 | Shift Management | Configurable shifts and windows. |
| P3 | Leave / Permission Requests | Wire `leave_requests`; approval workflow. |
| P3 | Biometric Face Recognition | Replace ML Kit detection with identity matching. |
| P3 | Web Admin Dashboard | Browser console for admins. |
| P4 | Payroll Integration | Attendance → payroll hooks. |
| P4 | Attendance Analytics & Reports | Trends, anomalies, exportable reports. |
| P4 | Dark Mode & Multi-language | Theming + i18n (id/en). |
| P4 | Manage Teacher Accounts | Admin CRUD over teacher profiles. |

---

## 20. Appendix

### 20.1 Status & Enum Reference

- `profiles.role`: `teacher`, `admin`.
- `attendance.status`: `present`, `late`, `checked_out`, `auto_checkout`.
- `attendance.processing_status`: `valid`, `failed_location`.
- `notifications.type`: `attendance_success`, `late_attendance`, `outside_radius`, `checkout_reminder`, `auto_checkout`, `system_announcement`.
- `leave_requests.status`: `pending`, `approved`, `rejected`.

### 20.2 Distance Calculation (Haversine)

```
a = sin²(Δφ/2) + cos φ1 · cos φ2 · sin²(Δλ/2)
c = 2 · atan2(√a, √(1−a))
distance_m = R · c        (R = 6371000 m)
valid = distance_m ≤ school.allowed_radius_m
```

### 20.3 Time-Window Reference (school tz)

| Event | Window |
|---|---|
| Check-in opens | 06:00 |
| On-time until | 07:15 |
| Late after | 07:15 |
| Check-out opens | 16:00 |
| Reminders | 20:00 → 04:00, every 15 min |
| Auto check-out | 04:00 |

### 20.4 Glossary

- **Geofence:** circular area (center = school coords, radius = `allowed_radius_m`) within which attendance is location-valid.
- **Processing status:** validation outcome independent of the attendance lifecycle status.
- **Auto check-out:** server-applied closure of an open record at 04:00.
- **Server-authoritative:** the server, not the client, decides time- and location-based outcomes.

---

### 20.5 Complete SQL DDL (Reference Implementation)

The following DDL is a reference the coding agent may apply via Supabase migrations. Adjust names only if a conflict exists; keep constraints and indices intact as they enforce business rules.

```sql
-- ========== schools ==========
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
create index idx_schools_name on public.schools(name);

-- ========== profiles ==========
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

-- ========== attendance ==========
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

-- ========== notifications ==========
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
create index idx_notifications_created on public.notifications(created_at);

-- ========== holidays ==========
create table public.holidays (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id),
  holiday_date date not null,
  description text,
  created_at timestamptz default now(),
  constraint uq_holidays_school_date unique (school_id, holiday_date)
);
create index idx_holidays_school_date on public.holidays(school_id, holiday_date);

-- ========== leave_requests (future-ready) ==========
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
create index idx_leave_teacher on public.leave_requests(teacher_id);
create index idx_leave_status on public.leave_requests(status);

-- ========== updated_at trigger ==========
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;

create trigger trg_schools_updated before update on public.schools
  for each row execute function public.set_updated_at();
create trigger trg_profiles_updated before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger trg_attendance_updated before update on public.attendance
  for each row execute function public.set_updated_at();

-- ========== RLS ==========
alter table public.profiles enable row level security;
alter table public.attendance enable row level security;
alter table public.notifications enable row level security;
alter table public.holidays enable row level security;
alter table public.leave_requests enable row level security;
```

### 20.6 New-User Handler (profiles bootstrap)

```sql
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.profiles (id, email, full_name, school_id, role)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name',''),
    (new.raw_user_meta_data->>'school_id')::uuid,
    'teacher'
  );
  return new;
end; $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
```

### 20.7 Requirements Traceability Matrix

| Requirement | Business Rule(s) | Screen(s) | Acceptance Criteria |
|---|---|---|---|
| FR-AUTH-1..7 | BR-23 | Splash, Login, Register, Forgot, Profile | AC-AUTH-1..5 |
| FR-HOME-1..7 | BR-1..5, BR-20 | Teacher Home | AC-HOME-1..3 |
| FR-CI-1..5 | BR-1,2,3,10,11,14,16,17,18 | Check-In, Face | AC-CI-1..6, AC-GPS-1..2 |
| FR-CO-1..5 | BR-4,5,12,20,21 | Check-Out, Face | AC-CO-1..3 |
| FR-REM-1..5 | BR-6,7,8,9,13,26,27..30 | (server) | AC-REM-1..3 |
| FR-GPS-1..4 | BR-16 | Check-In, Detail | AC-GPS-1..2 |
| FR-FACE-1..4 | BR-17 | Face Verification | AC-CI-5 |
| FR-HIST-1..3 | — | History | AC-HIST-1..2 |
| FR-DET-1 | BR-21 | Attendance Detail | AC-DET-1 |
| FR-NOTIF-1..2 | BR-27..31 | Notifications | AC-NOTIF-1 |
| FR-PROF-1..4 | BR-24 | Profile, Edit, Password | AC-PROF-1..2 |
| FR-ADM-1..10 | BR-25, BR-15 | Admin module | AC-ADM-1..4 |

### 20.8 Definition of Done (per feature)

A feature is Done when: (1) all its Acceptance Criteria pass; (2) loading/empty/success/error states are implemented; (3) business rules are enforced server-side where specified; (4) RLS prevents cross-tenant access; (5) analyze/lints are clean and unit/widget tests for its use cases pass; (6) it degrades gracefully offline per §14.5.


### 20.9 Suggested Build Milestone Plan

An implementation order that keeps the app runnable at each step. Each milestone ends with its Acceptance Criteria passing.

**M0 — Foundation.** Supabase project, migrations (all tables, RLS, triggers, `handle_new_user`), storage buckets, seed a school. Flutter scaffold with core (config, router, theme, error), Supabase init, secure storage. *Exit:* app boots to Splash → Login; RLS verified with two test users.

**M1 — Authentication.** Register, Login, Forgot, session restore, logout, role-based routing. *Exit:* AC-AUTH-1..5 pass.

**M2 — Home & Location.** Realtime clock, greeting, today status lookup, GPS status + live distance, permission handling. *Exit:* AC-HOME-1..3 pass.

**M3 — Check-In.** Time gates, geofence validity, face detection + capture + upload, server status derivation, success + notifications, duplicate prevention. *Exit:* AC-CI-1..6, AC-GPS-1..2 pass.

**M4 — Check-Out.** 16:00 gate, precondition, face, duration computation. *Exit:* AC-CO-1..3 pass.

**M5 — History, Detail, Notifications, Profile.** Ranges/filter/search, evidence detail, notification feed with read status, profile view/edit/change-password. *Exit:* AC-HIST/DET/NOTIF/PROF pass.

**M6 — Scheduler.** Edge Function for reminders (20:00–04:00 / 15 min) and auto check-out at 04:00, idempotent. *Exit:* AC-REM-1..3 pass.

**M7 — Admin.** Dashboard, Today (realtime), Teacher List/Detail, Recap, Monthly stats/charts, search/filter, RLS isolation. *Exit:* AC-ADM-1..4 pass.

**M8 — Hardening.** Offline read cache + banners, error/failure model coverage, accessibility pass, performance tuning to NFR targets, test coverage to target, CI green.

### 20.10 Acceptance Criteria Summary (checklist)

- [ ] Splash routes by session and role.
- [ ] Register creates teacher profile + verification.
- [ ] Login stores tokens in Keychain and routes by role.
- [ ] Home shows ticking clock, GPS status, live distance, today status, monthly summary.
- [ ] Check-in blocked before 06:00; present ≤ 07:15; late after; face required; duplicate blocked.
- [ ] Out-of-range check-in rejected (`OUT_OF_RANGE`); no row, no notification.
- [ ] Check-out disabled before 16:00; requires same-day check-in; computes duration.
- [ ] Reminders 20:00→04:00 every 15 min; auto check-out at 04:00 with distinct status.
- [ ] Server-authoritative time/geofence defeats client manipulation.
- [ ] History ranges/filter/search; detail shows full evidence.
- [ ] Notifications with correct types and read status.
- [ ] Profile view/edit/change-password/logout.
- [ ] Admin sees only same-school data; teacher blocked from admin endpoints.
- [ ] Admin Today updates within 5 s; recap totals correct; charts match data.
- [ ] All four UI states implemented on every screen.
- [ ] RLS, unique index, and CHECK constraints enforce rules at the DB.


*End of Document — Go Attendance PRD v1.0*
