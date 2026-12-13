// Supabase Edge Function: award-onyx-points
// Stands in for functions/index.js:awardOnyxPoints — see that file's
// comment for the full rationale (fixed server-side amount, one-time claim
// per challenge via a reward flag, state transition and balance change
// applied in one Firestore transaction).
//
// Audit H9: this function used to *read* `isAccepted` / `isCompleted` as a
// precondition, while the client wrote them. The one-time reward flags
// capped each challenge document at one payout, but nothing stopped a
// client from creating a fresh challenge with both flags already true and
// claiming 110 points, as often as it liked. firestore.rules now forbids
// the client from writing those fields at all, so this function performs
// the transition itself, in the same transaction that sets the reward flag
// and increments the balance. The client's role is reduced to asking.
//
// What this does NOT prove is that the user really did the challenge --
// completion is self-reported by tapping a button, and there is no
// objective signal to check it against. What it does enforce is the state
// machine: accept before complete, one payout each, fixed amounts, and no
// client-authored state.
//
// Deploy:
//   npx supabase functions deploy award-onyx-points --no-verify-jwt

import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";
import { beginTransactionAndGet, commitTransaction } from "../_shared/firebase-rest.ts";

type Award = {
  /** Fixed, server-side point amount. Never read from the request. */
  amount: number;
  /** Must already be true on the challenge, or null when nothing is needed. */
  requires: string | null;
  /** Must NOT already be true on the challenge: the state this call sets. */
  sets: string;
  /** One-time claim marker, so the same action can never pay out twice. */
  flag: string;
};

const ONYX_POINT_AWARDS: Record<string, Award> = {
  challenge_accepted: {
    amount: 10,
    requires: null,
    sets: "isAccepted",
    flag: "rewardedAccept",
  },
  challenge_completed: {
    // A challenge has to be accepted before it can be completed, otherwise
    // one call could collect the 100 without ever collecting the 10.
    amount: 100,
    requires: "isAccepted",
    sets: "isCompleted",
    flag: "rewardedComplete",
  },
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
    if (award.requires && !challenge[award.requires]) {
      await commitTransaction(transactionId, []);
      return jsonResponse(
        { error: `Challenge is not in the required state (${award.requires}).` },
        400,
      );
    }
    if (challenge[award.sets]) {
      await commitTransaction(transactionId, []);
      return jsonResponse({ error: "Challenge is already in that state." }, 409);
    }
    if (challenge[award.flag]) {
      await commitTransaction(transactionId, []);
      return jsonResponse(
        { error: "This challenge has already been rewarded for this action." },
        409,
      );
    }

    // State transition, one-time claim marker and balance change all commit
    // together, or none of them do.
    const fields: Record<string, unknown> = {
      [award.sets]: true,
      [award.flag]: true,
    };
    if (award.sets === "isCompleted") {
      fields.completedAt = new Date();
    }

    await commitTransaction(transactionId, [
      { kind: "updateFields", path: challengePath, fields, exists: true },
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
