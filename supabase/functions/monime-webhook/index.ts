// Receives Monime webhooks, verifies the HMAC-SHA256 signature, and settles payments.
// Secret: MONIME_WEBHOOK_SECRET (from Monime dashboard → Webhooks). Deploy with --no-verify-jwt.
import { createClient } from "jsr:@supabase/supabase-js@2";

async function verify(raw: string, header: string | null): Promise<boolean> {
  if (!header) return false;
  const parts = Object.fromEntries(header.split(",").map((p) => p.trim().split("=", 2) as [string, string]));
  const t = Number(parts.t), sig = parts.v1;
  if (!t || !sig) return false;
  const now = Math.floor(Date.now() / 1000);
  if (now - t > 300 || t - now > 60) return false; // replay window
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(Deno.env.get("MONIME_WEBHOOK_SECRET")!),
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${parts.t}_${raw}`)));
  const expected = btoa(String.fromCharCode(...mac));
  if (expected.length !== sig.length) return false;
  let diff = 0;
  for (let i = 0; i < sig.length; i++) diff |= expected.charCodeAt(i) ^ sig.charCodeAt(i); // constant time
  return diff === 0;
}

Deno.serve(async (req) => {
  const raw = await req.text();
  if (!(await verify(raw, req.headers.get("monime-signature")))) return new Response("invalid signature", { status: 401 });

  const evt = JSON.parse(raw);
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

  // idempotency: ignore duplicates
  const { error: dup } = await admin.from("webhook_events").insert({ id: evt.event?.id, name: evt.event?.name, payload: evt });
  if (dup) return new Response("duplicate", { status: 200 });

  const name: string = evt.event?.name ?? "";
  const sessionId: string | undefined = evt.data?.id ?? evt.object?.id;
  if (name.startsWith("checkout_session.") && sessionId) {
    const status = name === "checkout_session.completed" ? "verified" : name === "checkout_session.cancelled" ? "cancelled" : "expired";
    const reason = status === "cancelled" ? "The payment was cancelled on the Monime page." : status === "expired" ? "The payment link expired before payment was completed." : null;
    await admin.from("payments")
      .update({ status, completed_at: new Date().toISOString(), failure_reason: reason })
      .eq("provider_session_id", sessionId).eq("status", "pending");
  }
  return new Response("ok", { status: 200 });
});
