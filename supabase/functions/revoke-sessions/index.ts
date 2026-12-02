// Supabase Edge Function: revoke-sessions
// Stands in for functions/index.js:revokeSessions ("Log Out of All
// Devices") — see that file's comment for why this matters (refresh tokens
// otherwise survive indefinitely).
//
// Deploy:
//   npx supabase functions deploy revoke-sessions --no-verify-jwt

import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";
import { revokeRefreshTokens } from "../_shared/firebase-rest.ts";

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    const user = await requireFirebaseUser(req);
    await revokeRefreshTokens(user.uid);
    return jsonResponse({ success: true });
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("revoke-sessions error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
