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
// Deploy:
//   npx supabase secrets set GEMINI_API_KEY=<your key>
//   npx supabase functions deploy extract-transaction
// (If the CLI gives you trouble locally, you can also paste this file's
// contents directly into the Function editor in the Supabase Dashboard —
// Edge Functions -> Create a new function — no local Node/CLI needed.)

import { serve } from "https://deno.land/std/http/server.ts";

const PROMPT = `You are extracting a financial transaction from a voice note recorded by a Pakistani user.

The user may speak Urdu, Roman Urdu (Urdu written in Latin letters), Punjabi,
English, or any mix of these in the same sentence. Recognize all of them.

Real speech is messy — the recording may include pauses, filler words
("umm", "yani", "matlab", "you know"), false starts, self-corrections,
background noise, or speech that's unusually fast or slow. Listen through
the ENTIRE recording before answering, and look past the disfluencies to
the actual facts being stated. If the user restarts or corrects themselves
mid-sentence (e.g. "paanch sou — nahi nahi, saat sou"), use the CORRECTED
final value, not the first one said.

RULES:
1. Extract ONLY what is clearly stated. If a field is genuinely not
   mentioned anywhere in the recording, use null — do not guess.
2. Amounts spoken in words: "do hazar" = 2000, "paanch sou" = 500,
   "do lakh" = 200000, "dhai hazar" = 2500, "sava lakh" = 125000, "saade
   teen sou" = 350. Numbers may be spoken in groups — read the full amount
   as one number, not digit-by-digit.
3. "category" is free text describing what the money was for (e.g. "food",
   "transport", "bills") — do not force it into a fixed list.
4. "payment_method" is free text (e.g. "cash", "easypaisa", "card", "bank transfer").
5. transaction_type must be exactly "credit" (paisa aaya/mila) or "debit"
   (paisa gaya/kharch hua) — infer from context.
6. confidence (0.0-1.0) reflects ONLY how clearly you could make out the
   fields you DID find (accounting for audio clarity and any
   disfluencies) — missing fields don't lower it.
7. If a date isn't mentioned, use null (the app defaults to today).

Return ONLY a raw JSON object, no markdown fences, no commentary, matching exactly this shape:
{
  "transcript": "string, exactly what was said, in the language(s) it was spoken",
  "amount": 0.0,
  "merchant_or_payee": "string or null",
  "category": "string or null",
  "payment_method": "string or null",
  "transaction_type": "credit" | "debit" | null,
  "date_mentioned": "string or null",
  "notes": "string or null",
  "confidence": 0.0
}`;

// gemini-2.5-flash first — it's the current-generation model with the best
// documented audio-understanding support. gemini-1.5-flash (used by this
// app's older, image-only Gemini call sites) was dropped from this list:
// that model is old enough by now that it may already be deprecated, and
// its multimodal support was never confirmed for audio input specifically
// (only images, via the receipt scanner) — so it wasn't a safe assumption
// to carry over here. Fallbacks stay in case 2.5-flash has an outage.
const MODELS_TO_TRY = ["gemini-2.5-flash", "gemini-2.0-flash", "gemini-flash-latest"];

function cleanJson(text: string): string {
  let cleaned = text.replaceAll("```json", "").replaceAll("```", "").trim();
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start !== -1 && end !== -1 && end > start) {
    return cleaned.substring(start, end + 1);
  }
  return cleaned;
}

serve(async (req) => {
  try {
    const { audio, mimeType } = await req.json();
    if (!audio || !mimeType) {
      return new Response(
        JSON.stringify({ error: "Missing 'audio' or 'mimeType' in request body." }),
        { status: 400, headers: { "Content-Type": "application/json" } },
      );
    }

    const GEMINI_API_KEY = Deno.env.get("GEMINI_API_KEY");
    if (!GEMINI_API_KEY) {
      return new Response(
        JSON.stringify({ error: "GEMINI_API_KEY secret is not set on this function." }),
        { status: 500, headers: { "Content-Type": "application/json" } },
      );
    }

    let lastError = "";

    for (const model of MODELS_TO_TRY) {
      try {
        const geminiRes = await fetch(
          `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${GEMINI_API_KEY}`,
          {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              contents: [{
                parts: [
                  { inlineData: { mimeType, data: audio } },
                  { text: PROMPT },
                ],
              }],
              // gemini-2.5-flash "thinks" (extended reasoning) by default,
              // which adds real latency for a task this simple. Turning it
              // off cuts response time noticeably; older models in the
              // fallback chain just ignore this field if unsupported.
              generationConfig: {
                thinkingConfig: { thinkingBudget: 0 },
              },
            }),
          },
        );

        if (!geminiRes.ok) {
          lastError = `${model}: HTTP ${geminiRes.status} — ${await geminiRes.text()}`;
          continue;
        }

        const data = await geminiRes.json();
        const text = data?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (!text) {
          lastError = `${model}: no extractable content in response`;
          continue;
        }

        const parsed = JSON.parse(cleanJson(text));
        return new Response(JSON.stringify(parsed), {
          status: 200,
          headers: { "Content-Type": "application/json" },
        });
      } catch (modelErr) {
        lastError = `${model}: ${modelErr.message}`;
        continue;
      }
    }

    return new Response(
      JSON.stringify({ error: `All models failed. Last error: ${lastError}` }),
      { status: 502, headers: { "Content-Type": "application/json" } },
    );
  } catch (e) {
    return new Response(JSON.stringify({ error: e.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
