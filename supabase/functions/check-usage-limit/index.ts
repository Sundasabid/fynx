// Compatibility endpoint for older app versions. Voice and receipt scanning
// are available without subscription quotas for every authenticated user.
import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";

const ALLOWED_FEATURES = new Set(["voice", "ocr"]);

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    await requireFirebaseUser(req);
    const { feature } = await req.json().catch(() => ({}));

    if (typeof feature !== "string" || !ALLOWED_FEATURES.has(feature)) {
      return jsonResponse({ error: "`feature` must be 'voice' or 'ocr'." }, 400);
    }

    return jsonResponse({ allowed: true, remaining: -1 });
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("check-usage-limit error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
