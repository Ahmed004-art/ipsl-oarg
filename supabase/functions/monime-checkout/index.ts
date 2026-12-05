// Creates (or reuses) a Monime checkout session for an application fee, and reports its status.
// Settlement is automatic: Monime's own session status decides verified / cancelled / expired.
// Secrets (server-side only): MONIME_ACCESS_TOKEN, MONIME_SPACE_ID
import { createClient, SupabaseClient } from "jsr:@supabase/supabase-js@2";

const MONIME = "https://api.monime.io/v1";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
const monimeHeaders = () => ({
  Authorization: `Bearer ${Deno.env.get("MONIME_ACCESS_TOKEN")}`,
  "Monime-Space-Id": Deno.env.get("MONIME_SPACE_ID")!,
  "Content-Type": "application/json",
});

const REASONS: Record<string, string> = {
  cancelled: "The payment was cancelled on the Monime page.",
  expired: "The payment link expired before payment was completed.",
};

/** Asks Monime for the real session status and settles the payment row. */
export async function settle(admin: SupabaseClient, pay: any): Promise<string> {
  if (pay.status !== "pending" || !pay.provider_session_id) return pay.status;
  const r = await fetch(`${MONIME}/checkout-sessions/${pay.provider_session_id}`, { headers: monimeHeaders() });
  const res = r.ok ? (await r.json())?.result : null;
  let next = "pending";
  if (res?.status === "completed") next = "verified";
  else if (res?.status === "cancelled") next = "cancelled";
  else if (res?.status === "expired") next = "expired";
  else if (pay.expires_at && Date.now() > new Date(pay.expires_at).getTime() + 5 * 60_000) next = "expired"; // safety net
  const patch: Record<string, unknown> = { last_checked_at: new Date().toISOString() };
  if (next !== "pending") Object.assign(patch, { status: next, completed_at: new Date().toISOString(), failure_reason: REASONS[next] ?? null });
  await admin.from("payments").update(patch).eq("id", pay.id).eq("status", "pending");
  return next;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
    const { data: { user }, error: authErr } = await admin.auth.getUser(jwt);
    if (authErr || !user) return json({ error: "Not signed in" }, 401);
    const body = await req.json();

    // ---- status check (also runs automatically every minute via monime-sync) ----
    if (body.action === "status") {
      const { data: pay } = await admin.from("payments").select("*").eq("id", body.payment_id).single();
      if (!pay || pay.payer_id !== user.id) return json({ error: "Payment not found" }, 404);
      const status = await settle(admin, pay);
      return json({ status, expires_at: pay.expires_at, reason: REASONS[status] ?? null });
    }

    // ---- create or reuse checkout ----
    const appId: string = body.application_id;
    const { data: app } = await admin.from("applications")
      .select("id, title, ip_type, status, applicant_id, reference_no, trademarks(nice_classes)").eq("id", appId).single();
    if (!app || app.applicant_id !== user.id) return json({ error: "Application not found" }, 404);

    const purpose = body.purpose === "renewal" ? "renewal" : "filing";
    const RENEWAL_ITEMS = ["Renewal", "Annual maintenance"];
    if (purpose === "renewal" && app.status !== "registered") return json({ error: "Only registered rights can be renewed" }, 409);
    if (purpose === "filing") {
      const { data: paid } = await admin.from("payments").select("id").eq("application_id", appId).eq("purpose", "filing").eq("status", "verified").limit(1);
      if (paid?.length) return json({ error: "This application is already paid" }, 409);
    }

    // Reuse a still-valid pending checkout instead of creating duplicates; settle stale ones first.
    const { data: open } = await admin.from("payments").select("*").eq("application_id", appId).eq("purpose", purpose)
      .eq("status", "pending").eq("payer_id", user.id).order("paid_at", { ascending: false });
    for (const p of open ?? []) {
      const st = await settle(admin, p);
      if (st === "verified") return json({ error: "This payment has already been completed", status: "verified" }, 409);
      if (st === "pending" && p.checkout_url && p.expires_at && new Date(p.expires_at).getTime() - Date.now() > 2 * 60_000) {
        return json({ payment_id: p.id, checkout_url: p.checkout_url, amount: Number(p.amount_sle), expires_at: p.expires_at, reused: true });
      }
      if (st === "pending") {   // about to expire: retire it so its code can no longer be used here
        await admin.from("payments").update({ status: "expired", failure_reason: "Replaced by a new payment link.", completed_at: new Date().toISOString() })
          .eq("id", p.id).eq("status", "pending");
      }
    }

    // Fee computed SERVER-SIDE from the official schedule (client amount is never trusted)
    const { data: allFees } = await admin.from("fee_schedule").select("item, amount_sle").eq("ip_type", app.ip_type);
    const fees = (allFees ?? []).filter((f) => RENEWAL_ITEMS.includes(f.item) === (purpose === "renewal"));
    const tm = Array.isArray(app.trademarks) ? app.trademarks[0] : app.trademarks;
    const classes = Math.max(1, tm?.nice_classes?.length ?? 1);
    const charged = fees.reduce((t, f) => t + Number(f.amount_sle) * (String(f.item).includes("per class") ? classes : 1), 0);
    if (charged <= 0) return json({ error: `No ${purpose} fee configured for this IP type` }, 400);

    const txRef = `IPSL-${Date.now().toString(36).toUpperCase()}`;
    const { data: pay, error: payErr } = await admin.from("payments").insert({
      application_id: appId, payer_id: user.id, amount_sle: charged, official_fee_sle: charged,
      method: "monime", provider: "monime", transaction_ref: txRef, status: "pending", purpose,
    }).select().single();
    if (payErr) throw payErr;

    const returnBase = body.return_url ?? "https://ipsl-oarg.vercel.app";
    const r = await fetch(`${MONIME}/checkout-sessions`, {
      method: "POST",
      headers: { ...monimeHeaders(), "Idempotency-Key": pay.id },
      body: JSON.stringify({
        name: `OARG ${purpose === "renewal" ? "renewal" : "IP"} fee – ${app.title}`.slice(0, 150),
        description: `${app.ip_type.replace("_", " ")} ${purpose} fee · ref ${txRef}`,
        reference: txRef,
        successUrl: `${returnBase}/applications/${appId}?payment=success`,
        cancelUrl: `${returnBase}/applications/${appId}?payment=cancelled`,
        lineItems: [{ type: "custom", name: `${app.ip_type.replace("_", " ")} ${purpose} fee`, quantity: 1,
          price: { currency: "SLE", value: Math.round(charged * 100) } }],
        brandingOptions: { primaryColor: "#0E7A4F" },
        metadata: { payment_id: pay.id, application_id: appId },
      }),
    });
    const out = await r.json();
    if (!r.ok || !out?.result?.redirectUrl) {
      await admin.from("payments").update({ status: "failed", failure_reason: "The payment provider could not start the checkout." }).eq("id", pay.id);
      return json({ error: out?.messages?.[0] ?? out?.error?.message ?? "Monime checkout failed" }, 502);
    }
    const expires = out.result.expireTime ?? new Date(Date.now() + 30 * 60_000).toISOString();
    await admin.from("payments").update({ provider_session_id: out.result.id, checkout_url: out.result.redirectUrl, expires_at: expires }).eq("id", pay.id);
    return json({ payment_id: pay.id, checkout_url: out.result.redirectUrl, amount: charged, expires_at: expires });
  } catch (e) {
    return json({ error: String((e as Error)?.message ?? e) }, 500);
  }
});
