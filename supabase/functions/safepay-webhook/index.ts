// Supabase Edge Function: safepay-webhook
//
// Called by Safepay's own servers (never by the app) when a payment's state
// changes. This is the SOURCE OF TRUTH for granting premium access — the
// client-side `onPaymentCompleted` callback in the app is UX feedback only,
// never trusted to grant access itself, since a modified/compromised client
// could call that callback without ever actually paying. Only this webhook,
// after verifying Safepay's own signature, is allowed to flip a user's
// `subscriptionTier` (see firestore.rules — direct client writes to that
// field are rejected).
//
// Verifies the request using the official SDK's `verify.webhook()` (HMAC
// over the raw parsed body, matching Safepay's own reference
// implementation exactly rather than a hand-rolled reimplementation).
//
// Deploy:
//   npx supabase functions deploy safepay-webhook --no-verify-jwt
// Then register this function's URL as the webhook endpoint in the Safepay
// dashboard (sandbox first): https://<project>.functions.supabase.co/safepay-webhook

import { Safepay } from "npm:@sfpy/node-sdk@3";
import { Environment } from "npm:@sfpy/node-sdk@3/dist/utils/index.js";
import { jsonResponse } from "../_shared/cors.ts";
import { beginTransactionAndGet, commitTransaction, createDocument } from "../_shared/firebase-rest.ts";

const SUBSCRIPTION_DAYS = 30;

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed." }, 405);
  }

  try {
    const apiKey = Deno.env.get("SAFEPAY_API_KEY");
    const v1Secret = Deno.env.get("SAFEPAY_V1_SECRET");
    const webhookSecret = Deno.env.get("SAFEPAY_WEBHOOK_SECRET");
    const environment =
      Deno.env.get("SAFEPAY_ENVIRONMENT") === "production"
        ? Environment.Production
        : Environment.Sandbox;

    if (!apiKey || !v1Secret || !webhookSecret) {
      console.error("safepay-webhook: secrets not configured");
      return jsonResponse({ error: "Not configured." }, 500);
    }

    const body = await req.json().catch(() => null);
    if (!body) {
      return jsonResponse({ error: "Invalid JSON body." }, 400);
    }

    const safepay = new Safepay({ environment, apiKey, v1Secret, webhookSecret });

    const valid = safepay.verify.webhook({
      body,
      headers: Object.fromEntries(req.headers.entries()),
    });
    if (!valid) {
      console.warn("safepay-webhook: signature verification failed");
      return jsonResponse({ error: "Invalid signature." }, 401);
    }

    const notification = body?.data?.notification;
    const tracker: string | undefined = notification?.tracker;
    const state: string | undefined = notification?.state;

    if (!tracker) {
      // Nothing to act on, but acknowledge so Safepay doesn't retry forever.
      return jsonResponse({ received: true });
    }

    // Only a successful payment grants access.
    if (state !== "PAID" && state !== "TRACKER_PAID") {
      return jsonResponse({ received: true, skipped: `state=${state}` });
    }

    // Idempotency: a redelivered webhook for the same tracker must not
    // extend the expiry a second time.
    const { created } = await createDocument("processedWebhooks", tracker, {
      processedAt: new Date().toISOString(),
    });
    if (!created) {
      return jsonResponse({ received: true, duplicate: true });
    }

    const sessionPath = `paymentSessions/${tracker}`;
    const { transactionId, docs } = await beginTransactionAndGet([sessionPath]);
    const session = docs[sessionPath] as { uid?: string } | null;

    if (!session?.uid) {
      await commitTransaction(transactionId, []);
      console.error(`safepay-webhook: no paymentSessions doc for tracker ${tracker}`);
      return jsonResponse({ received: true, error: "Unknown tracker." });
    }

    const expiresAt = new Date(Date.now() + SUBSCRIPTION_DAYS * 24 * 60 * 60 * 1000);

    await commitTransaction(transactionId, [
      {
        kind: "updateFields",
        path: `users/${session.uid}`,
        fields: { subscriptionTier: "paid", subscriptionExpiresAt: expiresAt },
      },
    ]);

    return jsonResponse({ received: true, uid: session.uid });
  } catch (err) {
    console.error("safepay-webhook error", err);
    // 500, not 200: an unexpected error here (e.g. a transient Firestore
    // hiccup) should make Safepay retry delivery, since a swallowed error
    // at this point means a real paying customer silently doesn't get
    // access. The deliberate "nothing to do" cases above (duplicate,
    // unknown tracker, non-paid state) return 200 on purpose — those won't
    // change on retry, so retrying them would just be noise.
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
