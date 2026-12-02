// Supabase Edge Function: check-usage-limit
//
// Server-side enforcement of the free-tier daily caps on Voice entry and OCR
// receipt scanning (5/day each, per FynX_Free_vs_Paid_Features.docx).
// Client-side-only limits are trivially bypassed (just don't call the
// decrement), so this is the actual enforcement boundary — the app calls
// this *before* letting the user into the Voice/OCR flow, not just for
// display purposes.
//
// Premium users short-circuit to unlimited without ever touching the
// counter. Free users get a calendar-day counter (UTC) at
// users/{uid}/_rateLimits/{feature}Daily, read-check-write in a single
// Firestore transaction — same pattern as generate-gemini-content's hourly
// Gemini rate limit, just a day window instead of an hour one.
//
// Deploy:
//   npx supabase functions deploy check-usage-limit --no-verify-jwt

import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";
import { beginTransactionAndGet, commitTransaction } from "../_shared/firebase-rest.ts";

const DAILY_LIMIT = 5;
const ALLOWED_FEATURES = new Set(["voice", "ocr"]);

function todayUtc(): string {
  return new Date().toISOString().slice(0, 10); // YYYY-MM-DD
}

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    const user = await requireFirebaseUser(req);
    const { feature } = await req.json().catch(() => ({}));

    if (typeof feature !== "string" || !ALLOWED_FEATURES.has(feature)) {
      return jsonResponse({ error: "`feature` must be 'voice' or 'ocr'." }, 400);
    }

    const userPath = `users/${user.uid}`;
    const limitPath = `users/${user.uid}/_rateLimits/${feature}Daily`;

    const { transactionId, docs } = await beginTransactionAndGet([userPath, limitPath]);
    const userDoc = docs[userPath] as { subscriptionTier?: string; subscriptionExpiresAt?: string } | null;

    const isPremium =
      userDoc?.subscriptionTier === "paid" &&
      (!userDoc.subscriptionExpiresAt || new Date(userDoc.subscriptionExpiresAt) > new Date());

    if (isPremium) {
      // No counter touched at all — nothing to commit, but the open
      // transaction still needs resolving.
      await commitTransaction(transactionId, []);
      return jsonResponse({ allowed: true, remaining: -1 });
    }

    const today = todayUtc();
    const data = docs[limitPath] as { date?: string; count?: number } | null;
    const count = data?.date === today ? (data.count ?? 0) : 0;

    if (count >= DAILY_LIMIT) {
      await commitTransaction(transactionId, [
        { kind: "set", path: limitPath, fields: { date: today, count } },
      ]);
      return jsonResponse({ allowed: false, remaining: 0 });
    }

    const newCount = count + 1;
    await commitTransaction(transactionId, [
      { kind: "set", path: limitPath, fields: { date: today, count: newCount } },
    ]);

    return jsonResponse({ allowed: true, remaining: DAILY_LIMIT - newCount });
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("check-usage-limit error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
