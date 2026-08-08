// Edge Function: attendance-scheduler
// Wired in M6 — see TDD §8.9 and §9.6. Runs every 15 minutes via pg_cron.
// Responsibilities:
//   1. Between 20:00 and 04:00 (school tz): insert `checkout_reminder` for
//      every teacher with an open `present`/`late` row, deduped per day.
//   2. At 04:00: close open rows with `status='auto_checkout'`,
//      `check_out_at=04:00 school tz`, and emit `auto_checkout` notification.
//
// Placeholder for M0; real implementation lands in M6.
export default function () {
  return new Response("attendance-scheduler: M6", { status: 501 });
}
