// Supabase Edge Function: award-onyx-points
// Stands in for functions/index.js:awardOnyxPoints — see that file's
// comment for the full rationale (fixed server-side amount, requires the
// challenge's own accepted/completed flag, one-time claim per challenge via
// a reward flag set in the same transaction).
//
// Deploy:
//   npx supabase functions deploy award-onyx-points --no-verify-jwt

import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";
import { beginTransactionAndGet, commitTransaction } from "../_shared/firebase-rest.ts";

const ONYX_POINT_AWARDS: Record<
  string,
  { amount: number; requires: string; flag: string }
> = {
  challenge_accepted: { amount: 10, requires: "isAccepted", flag: "rewardedAccept" },
  challenge_completed: { amount: 100, requires: "isCompleted", flag: "rewardedComplete" },
};

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    const user = await requireFirebaseUser(req);
    const { reason, challengeId } = await req.json().catch(() => ({}));

    const award = ONYX_POINT_AWARDS[reason];
    if (!award) {
      return jsonResponse({ error: `Unknown reward reason: ${reason}` }, 400);
    }
    if (typeof challengeId !== "string" || !challengeId) {
      return jsonResponse({ error: "`challengeId` is required." }, 400);
    }

    const challengePath = `users/${user.uid}/challenges/${challengeId}`;
    const userPath = `users/${user.uid}`;

    const { transactionId, docs } = await beginTransactionAndGet([challengePath]);
    const challenge = docs[challengePath] as Record<string, unknown> | null;

    if (!challenge) {
      // Still must resolve the open transaction before returning.
      await commitTransaction(transactionId, []);
      return jsonResponse({ error: "Challenge not found." }, 404);
    }
    if (!challenge[award.requires]) {
      await commitTransaction(transactionId, []);
      return jsonResponse(
        { error: `Challenge is not in the required state (${award.requires}).` },
        400,
      );
    }
    if (challenge[award.flag]) {
      await commitTransaction(transactionId, []);
      return jsonResponse(
        { error: "This challenge has already been rewarded for this action." },
        409,
      );
    }

    await commitTransaction(transactionId, [
      { kind: "updateFields", path: challengePath, fields: { [award.flag]: true }, exists: true },
      { kind: "increment", path: userPath, field: "onyxPoints", amount: award.amount },
    ]);

    return jsonResponse({ success: true, amount: award.amount });
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("award-onyx-points error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
