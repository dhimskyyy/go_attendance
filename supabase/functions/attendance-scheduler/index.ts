import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });

const requiredEnv = (name: string) => {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Missing ${name}`);
  return value;
};

const localParts = (instant: Date, timeZone: string) => {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hourCycle: "h23",
  }).formatToParts(instant);
  const value = (type: string) => parts.find((part) => part.type === type)?.value ?? "00";
  return {
    year: Number(value("year")),
    month: Number(value("month")),
    day: Number(value("day")),
    hour: Number(value("hour")),
    minute: Number(value("minute")),
    second: Number(value("second")),
    date: `${value("year")}-${value("month")}-${value("day")}`,
    minutesOfDay: Number(value("hour")) * 60 + Number(value("minute")),
  };
};

/** Converts an "HH:MM" string into minutes-of-day. */
const minutesOf = (hhmm: string) => {
  const [h, m] = (hhmm ?? "07:15").split(":").map(Number);
  return (Number.isFinite(h) ? h : 7) * 60 + (Number.isFinite(m) ? m : 15);
};

const localTimeToUtc = (date: string, time: string, timeZone: string) => {
  const [year, month, day] = date.split("-").map(Number);
  const [hour, minute] = time.split(":").map(Number);
  let utc = new Date(Date.UTC(year, month - 1, day, hour, minute, 0));

  for (let i = 0; i < 3; i += 1) {
    const rendered = localParts(utc, timeZone);
    const renderedUtc = Date.UTC(
      rendered.year,
      rendered.month - 1,
      rendered.day,
      rendered.hour,
      rendered.minute,
      rendered.second,
    );
    const targetUtc = Date.UTC(year, month - 1, day, hour, minute, 0);
    utc = new Date(utc.getTime() + targetUtc - renderedUtc);
  }

  return utc;
};

const isSchedulerAuthorized = (request: Request) => {
  const secret = Deno.env.get("ATTENDANCE_SCHEDULER_SECRET") ?? Deno.env.get("SCHEDULER_SECRET");
  if (!secret) return false;

  const headerSecret = request.headers.get("x-scheduler-secret");
  const authorization = request.headers.get("authorization") ?? "";
  const bearer = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";

  return headerSecret === secret || bearer === secret;
};

const insertLog = async (
  service: ReturnType<typeof createClient>,
  payload: Record<string, unknown>,
) => {
  const { error } = await service.from("scheduler_notification_log").insert(payload);
  if (!error) return true;
  if (error.code === "23505" || error.code === "409") return false;
  throw error;
};

const insertNotification = async (
  service: ReturnType<typeof createClient>,
  payload: Record<string, unknown>,
) => {
  const { error } = await service.from("notifications").insert(payload);
  if (error) throw error;
};

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);
  if (!isSchedulerAuthorized(request)) return json({ error: "Unauthorized" }, 401);

  const service = createClient(requiredEnv("SUPABASE_URL"), requiredEnv("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const now = new Date();
  const { data: schools, error: schoolsError } = await service
    .from("schools")
    .select("id, timezone, ontime_threshold");

  if (schoolsError) return json({ error: schoolsError.message }, 500);

  const summary = {
    utc_now: now.toISOString(),
    schools: schools?.length ?? 0,
    late_marked: 0,
    late_notifications_inserted: 0,
    open_records: 0,
    reminders_inserted: 0,
    reminders_skipped: 0,
    auto_checked_out: 0,
    auto_notifications_inserted: 0,
    auto_notifications_skipped: 0,
  };

  for (const school of schools ?? []) {
    const timeZone = school.timezone || "Asia/Jakarta";
    const local = localParts(now, timeZone);
    const thresholdMin = minutesOf(school.ontime_threshold || "07:15");

    // Phase windows in school-local time.
    const inLateWindow = local.minutesOfDay > thresholdMin;
    const inReminderWindow = local.hour >= 20 || local.hour < 4;
    const inAutoWindow = local.hour === 4 && local.minute < 15;

    if (!inLateWindow && !inReminderWindow && !inAutoWindow) continue;

    // ---- Phase 1: auto-mark teachers who skipped check-in as late ----
    if (inLateWindow) {
      // Skip holidays (BR-22) — no attendance rows are generated that day.
      const { data: holiday, error: holidayError } = await service
        .from("holidays")
        .select("id")
        .eq("school_id", school.id)
        .eq("holiday_date", local.date)
        .maybeSingle();

      if (holidayError) return json({ error: holidayError.message }, 500);

      if (!holiday) {
        const [teachersRes, rowsRes] = await Promise.all([
          service
            .from("profiles")
            .select("id")
            .eq("school_id", school.id)
            .eq("role", "teacher")
            .eq("is_active", true),
          service
            .from("attendance")
            .select("teacher_id")
            .eq("school_id", school.id)
            .eq("attendance_date", local.date),
        ]);

        if (teachersRes.error) return json({ error: teachersRes.error.message }, 500);
        if (rowsRes.error) return json({ error: rowsRes.error.message }, 500);

        const checkedIn = new Set((rowsRes.data ?? []).map((r) => r.teacher_id));
        const missing = (teachersRes.data ?? []).filter((t) => !checkedIn.has(t.id));

        if (missing.length > 0) {
          const lateRows = missing.map((t) => ({
            teacher_id: t.id,
            school_id: school.id,
            attendance_date: local.date,
            status: "late",
            is_late: true,
            processing_status: "valid",
          }));

          // Idempotent: unique (teacher_id, attendance_date) + ON CONFLICT DO NOTHING.
          const { data: inserted, error: insertError } = await service
            .from("attendance")
            .upsert(lateRows, {
              onConflict: "teacher_id,attendance_date",
              ignoreDuplicates: true,
            })
            .select("id, teacher_id");

          if (insertError) return json({ error: insertError.message }, 500);

          summary.late_marked += inserted?.length ?? 0;

          for (const row of inserted ?? []) {
            await insertNotification(service, {
              user_id: row.teacher_id,
              type: "late_attendance",
              title: "Terlambat hari ini",
              body: "Anda tidak melakukan presensi masuk. Status Anda hari ini adalah terlambat.",
              related_attendance_id: row.id,
            });
            summary.late_notifications_inserted += 1;
          }
        }
      }
    }

    // ---- Phase 2/3: check-out reminders + auto check-out (existing) ----
    if (!inReminderWindow && !inAutoWindow) continue;

    const { data: rows, error: rowsError } = await service
      .from("attendance")
      .select("id, teacher_id, school_id, attendance_date, check_in_at")
      .eq("school_id", school.id)
      .is("check_out_at", null)
      .in("status", ["present", "late"]);

    if (rowsError) return json({ error: rowsError.message }, 500);
    summary.open_records += rows?.length ?? 0;

    for (const row of rows ?? []) {
      if (inReminderWindow) {
        const inserted = await insertLog(service, {
          attendance_id: row.id,
          notification_type: "checkout_reminder",
          school_id: row.school_id,
          notification_date: local.date,
          cycle_key: `${local.hour.toString().padStart(2, "0")}:${local.minute < 15 ? "00" : local.minute < 30 ? "15" : local.minute < 45 ? "30" : "45"}`,
        });

        if (inserted) {
          await insertNotification(service, {
            user_id: row.teacher_id,
            type: "checkout_reminder",
            title: "Don\'t forget to check out",
            body: "You haven\'t checked out yet. Tap to check out.",
            related_attendance_id: row.id,
          });
          summary.reminders_inserted += 1;
        } else {
          summary.reminders_skipped += 1;
        }
      }

      if (inAutoWindow) {
        const checkOutAt = localTimeToUtc(local.date, "04:00", timeZone).toISOString();
        const { data: updated, error: updateError } = await service
          .from("attendance")
          .update({
            check_out_at: checkOutAt,
            status: "auto_checkout",
            updated_at: now.toISOString(),
          })
          .eq("id", row.id)
          .is("check_out_at", null)
          .in("status", ["present", "late"])
          .select("id, teacher_id, school_id");

        if (updateError) return json({ error: updateError.message }, 500);
        if (!updated?.length) continue;

        summary.auto_checked_out += 1;

        const inserted = await insertLog(service, {
          attendance_id: row.id,
          notification_type: "auto_checkout",
          school_id: row.school_id,
          notification_date: local.date,
          cycle_key: "auto-04:00",
        });

        if (inserted) {
          await insertNotification(service, {
            user_id: row.teacher_id,
            type: "auto_checkout",
            title: "Auto check-out applied",
            body: "You were automatically checked out at 04:00.",
            related_attendance_id: row.id,
          });
          summary.auto_notifications_inserted += 1;
        } else {
          summary.auto_notifications_skipped += 1;
        }
      }
    }
  }

  return json(summary);
});