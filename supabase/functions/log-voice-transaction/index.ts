// Supabase Edge Function: log-voice-transaction
//
// Penny's actual source of truth for transactions is Firestore (via
// Firebase Auth + Firestore security rules) — that write already happened
// on the client before this function is ever called. This function only
// mirrors the same voice transaction into Supabase's own `transactions`
// table, for whatever secondary use you have in mind for that data.
//
// Audit H1: this function used to take `firebase_uid` from the request
// body and trust it. It was also the one function left on Supabase's
// default JWT check, which the app's public anon key satisfies — and that
// key ships inside the APK. So anyone who unzipped the app could insert
// rows attributed to any user, or overwrite the mirror with fabricated
// data. It now verifies a Firebase ID token itself, exactly like every
// sibling function (see _shared/google-auth.ts), and takes the uid from
// the verified token's `sub` claim. A `firebase_uid` in the body is
// ignored.
//
// The `transactions` table has RLS enabled with NO client-facing policies
// (see supabase/migrations) — this function writes using the service-role
// key, which bypasses RLS by design; direct inserts from the Flutter app
// using the anon key are rejected.
//
// Deploy:
//   npx supabase functions deploy log-voice-transaction --no-verify-jwt
// (--no-verify-jwt because this verifies a *Firebase* ID token itself, not
// a Supabase one — also set via `verify_jwt = false` in config.toml.)
// SUPABASE_SERVICE_ROLE_KEY and SUPABASE_URL are available to every Edge
// Function automatically; FIREBASE_PROJECT_ID is already set for the other
// functions (Supabase secrets are project-wide).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { handleCorsPreflight, jsonResponse } from "../_shared/cors.ts";
import { AuthError, requireFirebaseUser } from "../_shared/google-auth.ts";

/// Guards against a mirror row that could never have come from the app:
/// the recorder caps a note at 120 s and the client clamps the amount
/// before saving to Firestore.
const MAX_AMOUNT = 10_000_000;

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed." }, 405);
  }

  try {
    // The uid comes from here and nowhere else.
    const user = await requireFirebaseUser(req);

    const body = await req.json().catch(() => null);
    if (!body || typeof body !== "object") {
      return jsonResponse({ error: "Invalid request body." }, 400);
    }

    const {
      amount,
      merchant_or_payee,
      category,
      payment_method,
      transaction_type,
      date,
      notes,
      transcript,
      extraction_confidence,
    } = body;

    if (typeof amount !== "number" || !Number.isFinite(amount) || amount <= 0) {
      return jsonResponse({ error: "A positive amount is required." }, 400);
    }
    if (amount > MAX_AMOUNT) {
      return jsonResponse({ error: "Amount is out of range." }, 400);
    }
    if (transaction_type !== undefined && transaction_type !== "credit" && transaction_type !== "debit") {
      return jsonResponse({ error: "transaction_type must be 'credit' or 'debit'." }, 400);
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const { error } = await supabaseAdmin.from("transactions").insert({
      firebase_uid: user.uid,
      amount,
      merchant_or_payee: merchant_or_payee ?? null,
      category: category ?? null,
      payment_method: payment_method ?? null,
      transaction_type: transaction_type ?? "debit",
      date: date ?? new Date().toISOString(),
      notes: notes ?? null,
      transcript: transcript ?? null,
      source: "voice",
      extraction_confidence: extraction_confidence ?? null,
    });

    if (error) {
      // Table/column details stay in the logs, not in the response.
      console.error("log-voice-transaction: insert failed", error.message);
      return jsonResponse({ error: "Could not record the transaction." }, 500);
    }

    return jsonResponse({ ok: true });
  } catch (err) {
    if (err instanceof AuthError) {
      return jsonResponse({ error: err.message }, err.status);
    }
    console.error("log-voice-transaction error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
