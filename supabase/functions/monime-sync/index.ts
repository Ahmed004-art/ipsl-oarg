// Scheduled every minute by pg_cron: settles every pending Monime payment automatically
// (verified / cancelled / expired) from Monime's own session status. Requires header
// x-cron-secret = CRON_SECRET. Deploy with verify_jwt = false.
import { createClient } from "jsr:@supabase/supabase-js@2";

const MONIME = "https://api.monime.io/v1";
const headers = () => ({ Authorization: `Bearer ${Deno.env.get("MONIME_ACCESS_TOKEN")}`, "Monime-Space-Id": Deno.env.get("MONIME_SPACE_ID")! });
const REASONS: Record<string, string> = {
  cancelled: "The payment was cancelled on the Monime page.",
  expired: "The payment link expired before payment was completed.",
};

Deno.serve(async (req) => {
  if (req.headers.get("x-cron-secret") !== Deno.env.get("CRON_SECRET")) return new Response("forbidden", { status: 403 });
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: pending } = await admin.from("payments").select("*").eq("status", "pending").eq("provider", "monime").limit(100);
  const summary: Record<string, number> = {};
  for (const pay of pending ?? []) {
    let next = "pending";
    if (pay.provider_session_id) {
      const r = await fetch(`${MONIME}/checkout-sessions/${pay.provider_session_id}`, { headers: headers() });
      const s = r.ok ? (await r.json())?.result?.status : null;
      if (s === "completed") next = "verified"; else if (s === "cancelled") next = "cancelled"; else if (s === "expired") next = "expired";
    }
    if (next === "pending" && pay.expires_at && Date.now() > new Date(pay.expires_at).getTime() + 5 * 60_000) next = "expired";
    if (next === "pending" && !pay.provider_session_id && Date.now() - new Date(pay.paid_at).getTime() > 15 * 60_000) next = "failed";
    const patch: Record<string, unknown> = { last_checked_at: new Date().toISOString() };
    if (next !== "pending") Object.assign(patch, { status: next, completed_at: new Date().toISOString(), failure_reason: REASONS[next] ?? "Checkout could not be created." });
    await admin.from("payments").update(patch).eq("id", pay.id).eq("status", "pending");
    summary[next] = (summary[next] ?? 0) + 1;
  }
  return new Response(JSON.stringify({ checked: pending?.length ?? 0, summary }), { headers: { "Content-Type": "application/json" } });
});
