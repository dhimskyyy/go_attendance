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

const parsePath = (path: string) => {
  // Expected format: {teacher_id}/{yyyy-mm-dd}/{checkin|checkout}.jpg
  const match = /^([0-9a-f-]{36})\/\d{4}-\d{2}-\d{2}\/(checkin|checkout)\.jpg$/.exec(path);
  if (!match) return null;
  return { teacherId: match[1], kind: match[2] };
};

// Edge Function: sign-photo-url
// Wired in M6 — see TDD §8.6. Returns signed URLs for evidence photos to
// authorized admins of the same school. Teachers resolve their own photos
// directly via storage RLS (owner reads), so this function only brokers
// admin reads across teacher prefixes.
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

  const { data: caller, error: callerError } = await callerClient
    .from("profiles")
    .select("id, role, school_id")
    .eq("id", userData.user.id)
    .single();

  if (callerError || !caller) return json({ error: "Profile not found" }, 403);
  if (caller.role !== "admin") return json({ error: "Admin role required" }, 403);

  let payload: { path?: unknown };
  try {
    payload = await request.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }

  const photoPath = typeof payload.path === "string" ? payload.path.trim() : "";
  const parsed = parsePath(photoPath);
  if (!parsed) {
    return json({ error: "Invalid photo path format" }, 400);
  }

  const service = createClient(
    requiredEnv("SUPABASE_URL"),
    requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
    { auth: { persistSession: false, autoRefreshToken: false } },
  );

  // Enforce same-school access: the photo must belong to a teacher in the
  // calling admin's school, otherwise the signed URL is refused.
  const { data: teacher, error: teacherError } = await service
    .from("profiles")
    .select("id, school_id, role")
    .eq("id", parsed.teacherId)
    .single();

  if (teacherError || !teacher) return json({ error: "Teacher not found" }, 404);
  if (teacher.role !== "teacher") return json({ error: "Not a teacher record" }, 403);
  if (teacher.school_id !== caller.school_id) {
    return json({ error: "Cross-school access denied" }, 403);
  }

  const { data: signedData, error: signError } = await service.storage
    .from("attendance-photos")
    .createSignedUrls([photoPath], 3600);

  if (signError) return json({ error: signError.message }, 500);

  const url = signedData?.find((item) => item.path === photoPath)?.signedUrl;
  if (!url) return json({ error: "Photo not found" }, 404);

  return json({ path: photoPath, kind: parsed.kind, signedUrl: url, expiresIn: 3600 });
});