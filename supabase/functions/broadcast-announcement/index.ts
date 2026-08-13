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

const MAX_TITLE = 80;
const MAX_BODY = 500;

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const auth = request.headers.get("authorization") ?? "";
  const bearer = auth.startsWith("Bearer ") ? auth.slice(7) : null;
  if (!bearer) return json({ error: "Missing bearer token" }, 401);

  const anon = createClient(requiredEnv("SUPABASE_URL"), requiredEnv("SUPABASE_ANON_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${bearer}` } },
  });

  const { data: userData, error: userError } = await anon.auth.getUser();
  if (userError || !userData.user) return json({ error: "Invalid session" }, 401);
  const userId = userData.user.id;

  const { data: caller, error: callerError } = await anon
    .from("profiles")
    .select("id, role, school_id")
    .eq("id", userId)
    .single();

  if (callerError || !caller) return json({ error: "Profile not found" }, 403);
  if (caller.role !== "admin") return json({ error: "Admin role required" }, 403);

  let payload: { title?: unknown; body?: unknown };
  try {
    payload = await request.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }

  const title = typeof payload.title === "string" ? payload.title.trim() : "";
  const body = typeof payload.body === "string" ? payload.body.trim() : "";

  if (!title) return json({ error: "title is required" }, 400);
  if (title.length > MAX_TITLE) return json({ error: `title exceeds ${MAX_TITLE} chars` }, 400);
  if (body.length > MAX_BODY) return json({ error: `body exceeds ${MAX_BODY} chars` }, 400);

  const service = createClient(requiredEnv("SUPABASE_URL"), requiredEnv("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: teachers, error: teachersError } = await service
    .from("profiles")
    .select("id")
    .eq("school_id", caller.school_id)
    .eq("role", "teacher")
    .eq("is_active", true);

  if (teachersError) return json({ error: teachersError.message }, 500);

  const teacherIds = (teachers ?? []).map((row) => row.id);
  const rows = teacherIds.map((id) => ({
    user_id: id,
    type: "system_announcement",
    title,
    body: body || null,
  }));

  if (!rows.length) return json({ success: true, sent: 0, school_id: caller.school_id });

  const { error: insertError } = await service.from("notifications").insert(rows);
  if (insertError) return json({ error: insertError.message }, 500);

  return json({ success: true, sent: rows.length, school_id: caller.school_id });
});
