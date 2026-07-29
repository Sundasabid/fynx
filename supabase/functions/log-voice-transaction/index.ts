// Supabase Edge Function: log-voice-transaction
//
// Penny's actual source of truth for transactions is Firestore (via
// Firebase Auth + Firestore security rules) — that write already happened
// on the client before this function is ever called. This function only
// mirrors the same voice transaction into Supabase's own `transactions`
// table, for whatever secondary use you have in mind for that data.
//
// IMPORTANT LIMITATION: Penny authenticates with Firebase Auth, not
// Supabase Auth, so there is no Supabase session/JWT to verify who's
// calling. This function trusts the `firebase_uid` sent in the request
// body without cryptographically verifying it. That's an acceptable
// trade-off for a best-effort secondary mirror of non-canonical data, but
// it means this table must NOT be treated as an authoritative or
// access-controlled record — anyone holding the app's public anon key can
// technically invoke this function directly (bypassing the app) with an
// arbitrary firebase_uid. If you need this table to be tamper-proof,
// verify the Firebase ID token's signature here first (e.g. against
// Google's public JWKs) before trusting the uid.
//
// The `transactions` table has RLS enabled with NO client-facing policies
// (see supabase/migrations) — this function writes using the service-role
// key, which bypasses RLS by design; direct inserts from the Flutter app
// using the anon key are rejected.
//
// Deploy:
//   npx supabase functions deploy log-voice-transaction
// (SUPABASE_SERVICE_ROLE_KEY and SUPABASE_URL are already available to
// every Edge Function automatically — no extra secret needed for those.)

import { serve } from "https://deno.land/std/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

serve(async (req) => {
  try {
    const body = await req.json();
    const {
      firebase_uid,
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

    if (!firebase_uid || typeof amount !== "number" || amount <= 0) {
      return new Response(
        JSON.stringify({ error: "firebase_uid and a positive amount are required." }),
        { status: 400, headers: { "Content-Type": "application/json" } },
      );
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const { error } = await supabaseAdmin.from("transactions").insert({
      firebase_uid,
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
      return new Response(JSON.stringify({ error: error.message }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ ok: true }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (e) {
    return new Response(JSON.stringify({ error: e.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
