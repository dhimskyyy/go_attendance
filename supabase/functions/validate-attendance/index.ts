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

const toRad = (degrees: number) => (degrees * Math.PI) / 180;

const haversineMeters = (lat1: number, lng1: number, lat2: number, lng2: number) => {
  const earthRadius = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 2 * earthRadius * Math.asin(Math.sqrt(a));
};

// Edge Function: validate-attendance
// Wired in M6 — see TDD §8.8/PRD. Server-side re-validation of geofence and
// time for an attendance attempt. The client device time and GPS are treated
// as untrusted; status derivation always uses the school timezone rules.
Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const auth = request.headers.get("authorization") ?? "";
  const bearer = auth.startsWith("Bearer ") ? auth.slice(7) : null;
  if (!bearer) return json({ error: "Missing bearer token" }, 401);

  const callerClient = createClient(
    requiredEnv("SUPABASE_URL"),
    requiredEnv("SUPABASE_ANON_KEY"),
    {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${bearer}` } },
    },
  );

  const { data: userData, error: userError } = await callerClient.auth.getUser();
  if (userError || !userData.user) return json({ error: "Invalid session" }, 401);
  const callerId = userData.user.id;

  const { data: caller, error: callerError } = await callerClient
    .from("profiles")
    .select("id, role, school_id")
    .eq("id", callerId)
    .single();

  if (callerError || !caller) return json({ error: "Profile not found" }, 403);

  let payload: {
    lat?: unknown;
    lng?: unknown;
    distance_m?: unknown;
    check_in_at?: unknown;
    teacher_id?: unknown;
  };
  try {
    payload = await request.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }

  const lat = Number(payload.lat);
  const lng = Number(payload.lng);
  const distanceM = Number(payload.distance_m);
  const checkInAt = new Date(String(payload.check_in_at ?? ""));
  const teacherId = String(payload.teacher_id ?? "");

  if (!Number.isFinite(lat) || !Number.isFinite(lng) || !Number.isFinite(distanceM)) {
    return json({ error: "lat, lng and distance_m must be numbers" }, 400);
  }
  if (Number.isNaN(checkInAt.getTime())) {
    return json({ error: "check_in_at must be an ISO timestamp" }, 400);
  }
  if (!teacherId) return json({ error: "teacher_id is required" }, 400);

  // Only the teacher themselves or an admin of the same school may request.
  if (caller.role !== "admin" && caller.id !== teacherId) {
    return json({ error: "Forbidden" }, 403);
  }

  const service = createClient(
    requiredEnv("SUPABASE_URL"),
    requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  const { data: teacher, error: teacherError } = await service
    .from("profiles")
    .select("id, school_id")
    .eq("id", teacherId)
    .single();

  if (teacherError || !teacher) return json({ error: "Teacher not found" }, 404);

  if (caller.role === "admin" && caller.school_id !== teacher.school_id) {
    return json({ error: "Cross-school access denied" }, 403);
  }

  const { data: school, error: schoolError } = await service
    .from("schools")
    .select("id, latitude, longitude, allowed_radius_m, timezone, checkin_start, ontime_threshold")
    .eq("id", teacher.school_id)
    .single();

  if (schoolError || !school) return json({ error: "School not found" }, 404);

  const serverDistance = haversineMeters(
    lat,
    lng,
    school.latitude,
    school.longitude,
  );

  const timeZone = school.timezone || "Asia/Jakarta";
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone,
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(checkInAt);
  const hourValue = (type: string) =>
    parts.find((part) => part.type === type)?.value ?? "00";
  const localTime = `${hourValue("hour")}:${hourValue("minute")}`;

  const inRange = distanceM <= school.allowed_radius_m && serverDistance <= school.allowed_radius_m;
  const tooEarly = localTime < school.checkin_start;
  const late = localTime > school.ontime_threshold;

  let status = "present";
  if (!inRange) status = "failed_location";
  else if (tooEarly) status = "too_early";
  else if (late) status = "late";

  return json({
    valid: inRange && !tooEarly,
    status,
    is_late: inRange && !tooEarly && late,
    distance_m: Math.round(serverDistance),
    server_distance_m: Math.round(serverDistance),
    allowed_radius_m: school.allowed_radius_m,
    school_time: localTime,
    timezone: timeZone,
  });
});