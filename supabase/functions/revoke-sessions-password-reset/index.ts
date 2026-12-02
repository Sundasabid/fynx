// Supabase Edge Function: revoke-sessions-password-reset
// Stands in for functions/index.js:revokeSessionsForPasswordReset — see
// that file's long comment for the full rationale. Critical invariants
// preserved here:
//   - Never reveals whether an email is registered: every path returns
//     the same {success: true}.
//   - Rate-limited per resolved account (3/day) so it can't be used to
//     harass a known email with repeated forced logouts.
//   - Unauthenticated by design (called right after sendPasswordResetEmail,
//     before the user is signed in).
//
// Deploy:
//   npx supabase functions deploy revoke-sessions-password-reset --no-verify-jwt

import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { beginTransactionAndGet, commitTransaction, getUserByEmail, revokeRefreshTokens } from "../_shared/firebase-rest.ts";

const MAX_REVOKES_PER_DAY = 3;
const WINDOW_MS = 24 * 60 * 60 * 1000;

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    const { email } = await req.json().catch(() => ({}));
    if (typeof email !== "string" || !email) {
      return jsonResponse({ success: true });
    }

    const user = await getUserByEmail(email.trim()).catch((err) => {
      console.warn("revoke-sessions-password-reset lookup failed", err);
      return null;
    });
    if (!user) {
      return jsonResponse({ success: true });
    }

    const path = `users/${user.localId}/_rateLimits/passwordResetRevoke`;
    const { transactionId, docs } = await beginTransactionAndGet([path]);
    const data = docs[path] as { windowStart?: number; count?: number } | null;
    const now = Date.now();
    const windowStart = data?.windowStart ?? now;
    const count = data?.count ?? 0;

    let allowed: boolean;
    if (!data || now - windowStart > WINDOW_MS) {
      await commitTransaction(transactionId, [
        { kind: "set", path, fields: { windowStart: now, count: 1 } },
      ]);
      allowed = true;
    } else if (count >= MAX_REVOKES_PER_DAY) {
      await commitTransaction(transactionId, [
        { kind: "set", path, fields: { windowStart, count } },
      ]);
      allowed = false;
    } else {
      await commitTransaction(transactionId, [
        { kind: "set", path, fields: { windowStart, count: count + 1 } },
      ]);
      allowed = true;
    }

    if (allowed) {
      await revokeRefreshTokens(user.localId).catch((err) =>
        console.warn("revokeRefreshTokens failed", err)
      );
    }

    return jsonResponse({ success: true });
  } catch (err) {
    // Never surface internals here either — same reasoning as above.
    console.error("revoke-sessions-password-reset error", err);
    return jsonResponse({ success: true });
  }
});
