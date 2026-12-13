// Supabase Edge Function: extract-transaction
//
// Takes a base64-encoded voice-note recording, sends it to Gemini for
// transcription + structured extraction, and returns the result. Category
// and payment method are returned as free text (not a fixed enum) because
// Penny's categories are per-user/customizable — the Flutter client clamps
// the guess against the user's actual category list
// (lib/core/utils/voice_category_matcher.dart) rather than this function
// enforcing a one-size-fits-all list.
//
// Uses a plain-prompted-JSON + model-fallback-chain approach rather than
// Gemini's structured-output API (responseSchema) — this mirrors the
// pattern already proven to work elsewhere in this app (see
// lib/data/services/gemini_receipt_processor.dart and
// lib/data/repositories/chat_repository_impl.dart), since a single
// structured-output call to one model name was returning 502s here.
//
// Security (see handler.ts for the full check order):
//   * Requires a valid Firebase ID token from a user with a verified email
//     (verified via _shared/google-auth.ts, same as the other functions).
//     The public Supabase anon key alone is no longer enough.
//   * Per-user hourly + daily limits stored server-side in Supabase
//     Postgres (_shared/rate-limit.ts, migration 0003), out of reach of any
//     client credential. Fails closed (503) if the limiter is unavailable.
//   * Body size capped before parsing; MIME allow-list; audio signature check.
//
// Deploy:
//   1. Apply supabase/migrations/0003_server_rate_limits.sql (SQL Editor or
//      `npx supabase db push`).
//   2. Secrets (GEMINI_API_KEY and FIREBASE_PROJECT_ID are already set for
//      the other functions; Supabase secrets are project-wide):
//        npx supabase secrets set GEMINI_API_KEY=<key> FIREBASE_PROJECT_ID=<id>
//   3. npx supabase functions deploy extract-transaction --no-verify-jwt
//      (--no-verify-jwt because this verifies a *Firebase* ID token itself,
//      not a Supabase one — also set via `verify_jwt = false` in config.toml.)

import { requireFirebaseUser } from "../_shared/google-auth.ts";
import { consumeRateLimit } from "../_shared/rate-limit.ts";
import { createHandler } from "./handler.ts";

Deno.serve(
  createHandler({
    verifyUser: requireFirebaseUser,
    consumeRateLimit: (subject, bucket, max, windowSeconds) =>
      consumeRateLimit(subject, bucket, max, windowSeconds),
    fetch: (input, init) => fetch(input, init),
    getGeminiApiKey: () => Deno.env.get("GEMINI_API_KEY"),
  }),
);
