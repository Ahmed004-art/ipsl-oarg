// Creates a Monime checkout session for an application fee, or syncs its status.
// Secrets (never shipped to the client):
//   MONIME_ACCESS_TOKEN, MONIME_SPACE_ID
import { createClient } from "jsr:@supabase/supabase-js@2";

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

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    // Authenticate caller from their JWT
    const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
    const { data: { user }, error: authErr } = await admin.auth.getUser(jwt);
    if (authErr || !user) return json({ error: "Not signed in" }, 401);

    const body = await req.json();

    // ---- status sync (fallback if webhook is delayed) ----
    if (body.action === "status") {
      const { data: pay } = await admin.from("payments").select("*").eq("id", body.payment_id).single();
      if (!pay || pay.payer_id !== user.id) return json({ error: "Payment not found" }, 404);
      if (pay.status !== "pending" || !pay.provider_session_id) return json({ status: pay.status });
      const r = await fetch(`${MONIME}/checkout-sessions/${pay.provider_session_id}`, { headers: monimeHeaders() });
      const s = (await r.json())?.result?.status;
      const next = s === "completed" ? "verified" : s === "cancelled" || s === "expired" ? "failed" : "pending";
      if (next !== "pending") {
        await admin.from("payments").update({ status: next, completed_at: new Date().toISOString() }).eq("id", pay.id).eq("status", "pending");
      }
      return json({ status: next });
    }

    // ---- create checkout ----
    const appId: string = body.application_id;
    const { data: app } = await admin.from("applications")
      .select("id, title, ip_type, status, applicant_id, reference_no, trademarks(nice_classes)")
      .eq("id", appId).single();
    if (!app || app.applicant_id !== user.id) return json({ error: "Application not found" }, 404);

    const purpose = body.purpose === "renewal" ? "renewal" : "filing";
    const RENEWAL_ITEMS = ["Renewal", "Annual maintenance"];
    if (purpose === "renewal") {
      if (app.status !== "registered") return json({ error: "Only registered rights can be renewed" }, 409);
    } else {
      const { data: existing } = await admin.from("payments").select("id")
        .eq("application_id", appId).eq("purpose", "filing").eq("status", "verified").limit(1);
      if (existing?.length) return json({ error: "This application is already paid" }, 409);
    }

    // Fee computed SERVER-SIDE from the official schedule (client amount is never trusted)
    const { data: allFees } = await admin.from("fee_schedule").select("item, amount_sle").eq("ip_type", app.ip_type);
    const fees = (allFees ?? []).filter((f) => RENEWAL_ITEMS.includes(f.item) === (purpose === "renewal"));
    const tm = Array.isArray(app.trademarks) ? app.trademarks[0] : app.trademarks;
    const classes = Math.max(1, tm?.nice_classes?.length ?? 1);
    const official = (fees ?? []).reduce((t, f) =>
      t + Number(f.amount_sle) * (String(f.item).includes("per class") ? classes : 1), 0);
    const charged = official;
    if (charged <= 0) return json({ error: `No ${purpose} fee configured for this IP type` }, 400);

    const txRef = `IPSL-${Date.now().toString(36).toUpperCase()}`;
    const { data: pay, error: payErr } = await admin.from("payments").insert({
      application_id: appId, payer_id: user.id, amount_sle: charged, official_fee_sle: official,
      method: "monime", provider: "monime", transaction_ref: txRef, status: "pending", purpose,
    }).select().single();
    if (payErr) throw payErr;

    const returnBase = body.return_url ?? "https://ipsl-oarg.vercel.app";
    const r = await fetch(`${MONIME}/checkout-sessions`, {
      method: "POST",
      headers: { ...monimeHeaders(), "Idempotency-Key": pay.id },
      body: JSON.stringify({
        name: `OARG ${purpose === "renewal" ? "renewal" : "IP"} fee – ${app.title}`.slice(0, 150),
        description: `${app.ip_type.replace("_", " ")} application fee`,
        reference: txRef,
        successUrl: `${returnBase}/applications/${appId}?payment=success`,
        cancelUrl: `${returnBase}/applications/${appId}?payment=cancelled`,
        lineItems: [{
          type: "custom", name: `${app.ip_type.replace("_", " ")} ${purpose} fee`, quantity: 1,
          price: { currency: "SLE", value: Math.round(charged * 100) }, // minor units
        }],
        brandingOptions: { primaryColor: "#0E7A4F" },
        metadata: { payment_id: pay.id, application_id: appId },
      }),
    });
    const out = await r.json();
    if (!r.ok || !out?.result?.redirectUrl) {
      await admin.from("payments").update({ status: "failed" }).eq("id", pay.id);
      return json({ error: out?.messages?.[0] ?? out?.error?.message ?? "Monime checkout failed", detail: out }, 502);
    }
    await admin.from("payments").update({ provider_session_id: out.result.id, checkout_url: out.result.redirectUrl }).eq("id", pay.id);
    return json({ payment_id: pay.id, checkout_url: out.result.redirectUrl, amount: charged, official_fee: official });
  } catch (e) {
    return json({ error: String((e as Error)?.message ?? e) }, 500);
  }
});
