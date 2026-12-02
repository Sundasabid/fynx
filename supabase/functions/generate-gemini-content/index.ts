// Supabase Edge Function: generate-gemini-content
//
// Stands in for the Firebase Cloud Function of the same purpose
// (functions/index.js:generateGeminiContent), which can't be deployed
// without the project's Blaze billing plan. Same contract: the client sends
// the exact Gemini REST `generateContent` body it built, this relays it
// with the server-held API key and returns the exact response — the app's
// prompt/parsing logic never needed to change, only where the network call
// to Gemini is made from.
//
// Deploy:
//   npx supabase secrets set GEMINI_API_KEY=<key> FIREBASE_PROJECT_ID=<id> \
//     FIREBASE_CLIENT_EMAIL=<service-account email> \
//     FIREBASE_PRIVATE_KEY=<service-account private key>
//   npx supabase functions deploy generate-gemini-content --no-verify-jwt
// (--no-verify-jwt because this verifies a *Firebase* ID token itself, not
// a Supabase one — also set via `verify_jwt = false` in config.toml.)

import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";
import { beginTransactionAndGet, commitTransaction } from "../_shared/firebase-rest.ts";

const MAX_CALLS_PER_HOUR = 30;
const WINDOW_MS = 60 * 60 * 1000;

/** Per-user sliding-hour counter at users/{uid}/_rateLimits/gemini — mirrors the original's `runTransaction`. */
async function enforceRateLimit(uid: string): Promise<void> {
  const path = `users/${uid}/_rateLimits/gemini`;
  const { transactionId, docs } = await beginTransactionAndGet([path]);
  const data = docs[path] as { windowStart?: number; count?: number } | null;
  const now = Date.now();
  const windowStart = data?.windowStart ?? now;
  const count = data?.count ?? 0;

  if (!data || now - windowStart > WINDOW_MS) {
    await commitTransaction(transactionId, [
      { kind: "set", path, fields: { windowStart: now, count: 1 } },
    ]);
    return;
  }

  if (count >= MAX_CALLS_PER_HOUR) {
    // Still must commit (or the open transaction lingers) — commit a no-op
    // write of the same state, then signal the limit to the caller.
    await commitTransaction(transactionId, [
      { kind: "set", path, fields: { windowStart, count } },
    ]);
    throw new Error("RATE_LIMITED");
  }

  await commitTransaction(transactionId, [
    { kind: "set", path, fields: { windowStart, count: count + 1 } },
  ]);
}

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  try {
    const user = await requireFirebaseUser(req);

    const { model, contents, tools, systemInstruction, generationConfig } =
      await req.json().catch(() => ({}));

    if (typeof model !== "string" || !model) {
      return jsonResponse({ error: "`model` is required." }, 400);
    }
    if (!Array.isArray(contents) || contents.length === 0) {
      return jsonResponse({ error: "`contents` must be a non-empty array." }, 400);
    }

    try {
      await enforceRateLimit(user.uid);
    } catch (err) {
      if (err instanceof Error && err.message === "RATE_LIMITED") {
        return jsonResponse(
          { error: "You've hit the hourly limit for Fynx AI requests. Please try again later." },
          429,
        );
      }
      throw err;
    }

    const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY");
    if (!GEMINI_API_KEY) {
      return jsonResponse({ error: "GEMINI_API_KEY secret is not set on this function." }, 500);
    }

    const body: Record<string, unknown> = { contents };
    if (tools) body.tools = tools;
    if (systemInstruction) body.systemInstruction = systemInstruction;
    if (generationConfig) body.generationConfig = generationConfig;

    const url =
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent` +
      `?key=${GEMINI_API_KEY}`;

    let geminiRes: Response;
    try {
      geminiRes = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(body),
      });
    } catch (err) {
      console.error("Gemini fetch failed", err);
      return jsonResponse({ error: "Could not reach Gemini." }, 503);
    }

    const json = await geminiRes.json();

    if (!geminiRes.ok) {
      console.warn("Gemini returned an error", geminiRes.status, json);
      const message = json?.error?.message || `Gemini request failed (${geminiRes.status})`;
      // Preserve the status-code substring the client's retry logic keys
      // off of (`.contains("429")` / `.contains("503")`), same as the
      // original Cloud Function's HttpsError message format.
      const status = geminiRes.status === 429 ? 429 : 503;
      return jsonResponse({ error: `${geminiRes.status}: ${message}` }, status);
    }

    return jsonResponse(json, 200);
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("generate-gemini-content error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
