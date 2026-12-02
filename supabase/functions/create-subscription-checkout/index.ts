// Supabase Edge Function: create-subscription-checkout
//
// Starts a Safepay payment session for a Fynx Premium purchase. Uses the
// official @sfpy/node-sdk (pure JS — axios + Node's crypto — runs fine
// under Deno via an npm: specifier, same approach as `jose` elsewhere in
// this project) instead of hand-rolling the REST calls, so the integration
// matches Safepay's own tested client exactly.
//
// The charge amount is a SERVER-SIDE constant, never client-supplied — the
// same reasoning as `award-onyx-points`' fixed reward amounts: if the
// client could pass its own `amount`, anyone could "buy" premium for PKR 1.
//
// NOTE: PREMIUM_MONTHLY_PRICE_PKR below is a placeholder — the feature-split
// doc explicitly left pricing out ("per request"). Set the real price here
// before going live.
//
// Deploy:
//   npx supabase secrets set SAFEPAY_API_KEY=... SAFEPAY_V1_SECRET=... \
//     SAFEPAY_WEBHOOK_SECRET=... SAFEPAY_ENVIRONMENT=sandbox
//   npx supabase functions deploy create-subscription-checkout --no-verify-jwt

import { Safepay } from "npm:@sfpy/node-sdk@3";
import { Environment } from "npm:@sfpy/node-sdk@3/dist/utils/index.js";
import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";
import { createDocument } from "../_shared/firebase-rest.ts";

// TODO: set the real monthly price once pricing is finalized.
const PREMIUM_MONTHLY_PRICE_PKR = 999;

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    const user = await requireFirebaseUser(req);

    const apiKey = Deno.env.get("SAFEPAY_API_KEY");
    const v1Secret = Deno.env.get("SAFEPAY_V1_SECRET");
    const webhookSecret = Deno.env.get("SAFEPAY_WEBHOOK_SECRET");
    const environment =
      Deno.env.get("SAFEPAY_ENVIRONMENT") === "production"
        ? Environment.Production
        : Environment.Sandbox;

    if (!apiKey || !v1Secret || !webhookSecret) {
      return jsonResponse({ error: "Safepay secrets are not configured on this function." }, 500);
    }

    const safepay = new Safepay({ environment, apiKey, v1Secret, webhookSecret });

    const { token: tracker } = await safepay.payments.create({
      amount: PREMIUM_MONTHLY_PRICE_PKR,
      currency: "PKR",
    });
    const tbt = await safepay.authorization.create();

    // Safepay's session-creation call has no metadata/uid field, so the
    // webhook (which only gets the tracker back, authenticated as Safepay's
    // servers rather than this user) needs its own way to know who paid.
    // This mapping is that link — written once here, read by the webhook.
    await createDocument("paymentSessions", tracker, {
      uid: user.uid,
      createdAt: new Date().toISOString(),
    });

    return jsonResponse({ tracker, tbt, environment });
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("create-subscription-checkout error", err);
    return jsonResponse({ error: "Could not start checkout." }, 500);
  }
});
