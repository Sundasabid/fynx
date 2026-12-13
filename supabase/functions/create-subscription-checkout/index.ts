// Retired checkout endpoint. Older app versions must not start new payments
// now that all features are available without a subscription.
import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    await requireFirebaseUser(req);
    return jsonResponse({
      error: "Subscriptions have ended. Update the app to access all features for free.",
    }, 410);
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("create-subscription-checkout error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
