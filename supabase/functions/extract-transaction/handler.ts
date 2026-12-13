// Request handling for the extract-transaction Edge Function (wired up in
// index.ts). Dependencies are injected so handler_test.ts can exercise
// every path without network access or real secrets.
//
// Order of checks (cheapest first, nothing billable before all pass):
//   1. Firebase ID token (Authorization: Bearer <token>)       -> 401
//   2. Verified email (same policy as the app's sign-in gate)  -> 403
//   3. Body size, read with a hard cap before parsing          -> 413
//   4. Payload shape, MIME allow-list, base64, audio signature -> 400/413/415
//   5. Server-side per-user rate limit (fails closed)          -> 429/503
//   6. Gemini call                                             -> 200/502

import { corsHeaders, handleCorsPreflight } from "../_shared/cors.ts";
import { AuthError } from "../_shared/google-auth.ts";
import type { RateLimitDecision } from "../_shared/rate-limit.ts";

// ---------------------------------------------------------------------------
// Limits
// ---------------------------------------------------------------------------

// The app caps recordings at 120 s (voice_transaction_screen.dart
// `_maxSeconds`) at 128 kbps AAC/Opus, about 1.9 MB. 3 MiB leaves headroom
// for container overhead and timer slack without allowing arbitrary uploads.
export const MAX_AUDIO_BYTES = 3 * 1024 * 1024;
// Smaller than any real recording (0.5 s at 128 kbps is ~8 KB).
export const MIN_AUDIO_BYTES = 1024;
// base64 inflates by 4/3; plus a little room for the JSON envelope.
export const MAX_BODY_BYTES = Math.ceil(MAX_AUDIO_BYTES / 3) * 4 + 16 * 1024;

// Exactly the MIME types the app sends (voice_transaction_screen.dart):
// AAC normally, Opus/Ogg as the fallback encoder. Both are Gemini-supported.
export const ALLOWED_MIME_TYPES = new Set(["audio/aac", "audio/ogg"]);

// Abuse limits, not a product quota. Voice entry is free and unlimited for
// normal use (see check-usage-limit), so these sit well above realistic
// manual usage while capping what one account can cost per hour/day.
export const RATE_LIMITS = [
  { bucket: "voice_extract:hour", max: 30, windowSeconds: 60 * 60 },
  { bucket: "voice_extract:day", max: 150, windowSeconds: 24 * 60 * 60 },
] as const;

// ---------------------------------------------------------------------------
// Prompt & model chain (unchanged from the original function)
// ---------------------------------------------------------------------------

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

export const MODELS_TO_TRY = ["gemini-flash-latest", "gemini-3.8-flash"];

function cleanJson(text: string): string {
  const cleaned = text.replaceAll("```json", "").replaceAll("```", "").trim();
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start !== -1 && end !== -1 && end > start) {
    return cleaned.substring(start, end + 1);
  }
  return cleaned;
}

// ---------------------------------------------------------------------------
// Validation helpers
// ---------------------------------------------------------------------------

const BASE64_RE = /^[A-Za-z0-9+/]+={0,2}$/;

/** Lower-cases and strips parameters, e.g. "Audio/Ogg; codecs=opus" -> "audio/ogg". */
export function normalizeMimeType(mimeType: string): string {
  return mimeType.split(";")[0].trim().toLowerCase();
}

/** Decoded byte length of a padded standard-base64 string. */
export function base64DecodedLength(b64: string): number {
  const padding = b64.endsWith("==") ? 2 : b64.endsWith("=") ? 1 : 0;
  return (b64.length / 4) * 3 - padding;
}

/**
 * True if the first bytes match a known audio container: MP4/M4A (what the
 * `record` package writes for AAC on Android/iOS), raw AAC (ADTS/ADIF),
 * Ogg, or WebM/Matroska. Stops non-audio payloads (images, PDFs, text)
 * from being relayed to Gemini under an audio MIME type.
 */
export function looksLikeAudio(bytes: Uint8Array): boolean {
  if (bytes.length < 12) return false;
  const ascii = (from: number, to: number) => String.fromCharCode(...bytes.subarray(from, to));
  if (ascii(4, 8) === "ftyp") return true; // MP4 / M4A
  if (bytes[0] === 0xff && (bytes[1] & 0xf6) === 0xf0) return true; // AAC ADTS
  if (ascii(0, 4) === "ADIF") return true; // AAC ADIF
  if (ascii(0, 4) === "OggS") return true; // Ogg (Opus/Vorbis)
  if (bytes[0] === 0x1a && bytes[1] === 0x45 && bytes[2] === 0xdf && bytes[3] === 0xa3) {
    return true; // WebM / Matroska
  }
  return false;
}

function decodeBase64Prefix(b64: string, bytes: number): Uint8Array {
  // Decode only what's needed for the signature check. 16 base64 chars = 12 bytes.
  const chunk = b64.slice(0, Math.ceil(bytes / 3) * 4);
  const bin = atob(chunk);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

type ValidationResult =
  | { ok: true; audio: string; mimeType: string }
  | { ok: false; status: number; error: string };

export function validatePayload(payload: unknown): ValidationResult {
  if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
    return { ok: false, status: 400, error: "Invalid request body." };
  }
  const { audio, mimeType } = payload as Record<string, unknown>;
  if (typeof audio !== "string" || audio.length === 0 || typeof mimeType !== "string") {
    return { ok: false, status: 400, error: "Missing 'audio' or 'mimeType' in request body." };
  }

  const normalizedMime = normalizeMimeType(mimeType);
  if (!ALLOWED_MIME_TYPES.has(normalizedMime)) {
    return { ok: false, status: 415, error: "Unsupported audio format." };
  }

  if (audio.length % 4 !== 0 || !BASE64_RE.test(audio)) {
    return { ok: false, status: 400, error: "Audio must be base64-encoded." };
  }

  const size = base64DecodedLength(audio);
  if (size > MAX_AUDIO_BYTES) {
    return {
      ok: false,
      status: 413,
      error: "Recording is too large. Please keep voice notes under 2 minutes.",
    };
  }
  if (size < MIN_AUDIO_BYTES) {
    return { ok: false, status: 400, error: "Recording is too short or empty. Please try again." };
  }

  if (!looksLikeAudio(decodeBase64Prefix(audio, 12))) {
    return { ok: false, status: 415, error: "Unsupported audio format." };
  }

  return { ok: true, audio, mimeType: normalizedMime };
}

/** Reads the body as text, giving up (null) as soon as it exceeds `limit` bytes. */
export async function readBodyLimited(req: Request, limit: number): Promise<string | null> {
  const declared = req.headers.get("content-length");
  if (declared !== null && Number(declared) > limit) return null;
  if (!req.body) return "";

  const reader = req.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > limit) {
      await reader.cancel().catch(() => {});
      return null;
    }
    chunks.push(value);
  }
  const merged = new Uint8Array(total);
  let offset = 0;
  for (const c of chunks) {
    merged.set(c, offset);
    offset += c.byteLength;
  }
  return new TextDecoder().decode(merged);
}

// ---------------------------------------------------------------------------
// Handler
// ---------------------------------------------------------------------------

export interface ExtractDeps {
  /** Verifies the Firebase ID token; throws AuthError on failure. */
  verifyUser(req: Request): Promise<{ uid: string; emailVerified?: boolean }>;
  /** Records one request; throws if the limiter can't answer. */
  consumeRateLimit(
    subject: string,
    bucket: string,
    max: number,
    windowSeconds: number,
  ): Promise<RateLimitDecision>;
  fetch: typeof fetch;
  getGeminiApiKey(): string | undefined;
}

function json(body: unknown, status: number, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", ...extraHeaders },
  });
}

export function createHandler(deps: ExtractDeps): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    const preflight = handleCorsPreflight(req);
    if (preflight) return preflight;
    if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

    // 1. Authentication
    let user: { uid: string; emailVerified?: boolean };
    try {
      user = await deps.verifyUser(req);
    } catch (err) {
      if (err instanceof AuthError) return json({ error: err.message }, err.status);
      console.error("extract-transaction: auth check failed", err);
      return json({ error: "Internal error." }, 500);
    }

    // 2. Verified email. New accounts must verify before signing in (see
    // auth_repository_impl.dart), and unverified password accounts are
    // deleted after 48 h (prune-unverified-accounts), so this matches the
    // existing policy. It also stops throwaway accounts created straight
    // through the Firebase Auth REST API from using the paid AI call.
    if (user.emailVerified !== true) {
      return json({ error: "Please verify your email address to use voice entry." }, 403);
    }

    // 3. Size-capped body read
    const raw = await readBodyLimited(req, MAX_BODY_BYTES);
    if (raw === null) {
      return json(
        { error: "Recording is too large. Please keep voice notes under 2 minutes." },
        413,
      );
    }

    let payload: unknown;
    try {
      payload = JSON.parse(raw);
    } catch {
      return json({ error: "Invalid request body." }, 400);
    }

    // 4. Payload validation
    const validated = validatePayload(payload);
    if (!validated.ok) return json({ error: validated.error }, validated.status);

    // 5. Per-user rate limit, enforced server-side. Fails closed.
    try {
      for (const limit of RATE_LIMITS) {
        const decision = await deps.consumeRateLimit(
          user.uid,
          limit.bucket,
          limit.max,
          limit.windowSeconds,
        );
        if (!decision.allowed) {
          return json(
            { error: "You've made too many voice entries recently. Please try again later." },
            429,
            { "Retry-After": String(Math.max(decision.retryAfterSeconds, 1)) },
          );
        }
      }
    } catch (err) {
      console.error("extract-transaction: rate limiter unavailable", err);
      return json(
        { error: "Voice entry is temporarily unavailable. Please try again shortly." },
        503,
      );
    }

    // 6. Gemini
    const apiKey = deps.getGeminiApiKey();
    if (!apiKey) {
      console.error("extract-transaction: GEMINI_API_KEY is not set");
      return json({ error: "Voice entry is not configured." }, 500);
    }

    for (const model of MODELS_TO_TRY) {
      try {
        const geminiRes = await deps.fetch(
          `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              // Header instead of ?key= so the key never ends up in URL logs.
              "x-goog-api-key": apiKey,
            },
            body: JSON.stringify({
              contents: [{
                parts: [
                  { inlineData: { mimeType: validated.mimeType, data: validated.audio } },
                  { text: PROMPT },
                ],
              }],
              generationConfig: {
                thinkingConfig: { thinkingBudget: 0 },
              },
            }),
          },
        );

        if (!geminiRes.ok) {
          console.warn(
            `extract-transaction: ${model} HTTP ${geminiRes.status}`,
            (await geminiRes.text().catch(() => "")).slice(0, 500),
          );
          continue;
        }

        const data = await geminiRes.json();
        const text = data?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (typeof text !== "string" || !text) {
          console.warn(`extract-transaction: ${model} returned no text`);
          continue;
        }

        const parsed = JSON.parse(cleanJson(text));
        if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
          console.warn(`extract-transaction: ${model} returned non-object JSON`);
          continue;
        }

        return json(parsed, 200);
      } catch (err) {
        console.warn(`extract-transaction: ${model} failed`, err);
        continue;
      }
    }

    // Upstream details stay in the logs, not in the response.
    return json(
      {
        error:
          "Couldn't process the recording right now. Please try again or add the transaction manually.",
      },
      502,
    );
  };
}
