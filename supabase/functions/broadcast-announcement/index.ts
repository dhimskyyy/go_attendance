// Edge Function: broadcast-announcement
// Wired in M6 — see TDD §8.9. Admin RPC that inserts `system_announcement`
// notifications for a school's teachers.
//
// Placeholder for M0; real implementation lands in M6.
export default function () {
  return new Response("broadcast-announcement: M6", { status: 501 });
}
