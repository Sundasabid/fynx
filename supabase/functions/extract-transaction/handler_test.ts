// Run: deno test --allow-env --allow-net=deno.land,esm.sh,registry.npmjs.org \
//        supabase/functions/extract-transaction/ supabase/functions/_shared/
// (network is only for resolving the `npm:jose` import in google-auth.ts;
// no test touches Firebase, Supabase or Gemini — all are faked.)

import {
  assert,
  assertEquals,
  assertStringIncludes,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { AuthError } from "../_shared/google-auth.ts";
import type { RateLimitDecision } from "../_shared/rate-limit.ts";
import {
  base64DecodedLength,
  createHandler,
  type ExtractDeps,
  looksLikeAudio,
  MAX_AUDIO_BYTES,
  MAX_BODY_BYTES,
  normalizeMimeType,
  RATE_LIMITS,
} from "./handler.ts";

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

function toBase64(bytes: Uint8Array): string {
  let bin = "";
  const step = 0x8000;
  for (let i = 0; i < bytes.length; i += step) {
    bin += String.fromCharCode(...bytes.subarray(i, i + step));
  }
  return btoa(bin);
}

/** An M4A-looking buffer (ftyp box), like the `record` package writes for AAC. */
function m4a(size = 4096): Uint8Array {
  const b = new Uint8Array(size);
  b.set([0x00, 0x00, 0x00, 0x20, ...new TextEncoder().encode("ftypM4A ")], 0);
  return b;
}

const VALID_AUDIO = toBase64(m4a());

interface Calls {
  rateLimit: Array<{ subject: string; bucket: string; max: number; windowSeconds: number }>;
  fetch: Array<{ url: string; init?: RequestInit }>;
}

function geminiOk(payload: unknown): Response {
  return new Response(
    JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify(payload) }] } }] }),
    { status: 200, headers: { "Content-Type": "application/json" } },
  );
}

function makeDeps(overrides: Partial<ExtractDeps> = {}): { deps: ExtractDeps; calls: Calls } {
  const calls: Calls = { rateLimit: [], fetch: [] };
  const deps: ExtractDeps = {
    verifyUser: () => Promise.resolve({ uid: "user-123", emailVerified: true }),
    consumeRateLimit: (subject, bucket, max, windowSeconds): Promise<RateLimitDecision> => {
      calls.rateLimit.push({ subject, bucket, max, windowSeconds });
      return Promise.resolve({ allowed: true, remaining: 10, retryAfterSeconds: 0 });
    },
    fetch: (input, init) => {
      calls.fetch.push({ url: String(input), init });
      return Promise.resolve(geminiOk({ amount: 500, transaction_type: "debit", confidence: 0.9 }));
    },
    getGeminiApiKey: () => "test-gemini-key",
    ...overrides,
  };
  // Wrap overrides so calls are still recorded.
  if (overrides.consumeRateLimit) {
    const inner = overrides.consumeRateLimit;
    deps.consumeRateLimit = (s, b, m, w) => {
      calls.rateLimit.push({ subject: s, bucket: b, max: m, windowSeconds: w });
      return inner(s, b, m, w);
    };
  }
  if (overrides.fetch) {
    const inner = overrides.fetch;
    deps.fetch = (input, init) => {
      calls.fetch.push({ url: String(input), init });
      return inner(input, init);
    };
  }
  return { deps, calls };
}

function post(body: unknown, headers: Record<string, string> = {}): Request {
  return new Request("http://localhost/extract-transaction", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: "Bearer t", ...headers },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
}

// ---------------------------------------------------------------------------
// Method / CORS
// ---------------------------------------------------------------------------

Deno.test("OPTIONS preflight is answered without auth", async () => {
  const { deps } = makeDeps({ verifyUser: () => Promise.reject(new Error("must not be called")) });
  const res = await createHandler(deps)(new Request("http://x", { method: "OPTIONS" }));
  assertEquals(res.status, 200);
  assert(res.headers.get("Access-Control-Allow-Origin"));
  await res.body?.cancel();
});

Deno.test("non-POST methods are rejected with 405", async () => {
  const { deps } = makeDeps();
  const res = await createHandler(deps)(new Request("http://x", { method: "GET" }));
  assertEquals(res.status, 405);
  await res.body?.cancel();
});

// ---------------------------------------------------------------------------
// Authentication
// ---------------------------------------------------------------------------

Deno.test("missing/invalid Firebase token -> 401 and nothing billable runs", async () => {
  const { deps, calls } = makeDeps({
    verifyUser: () => Promise.reject(new AuthError("Sign in required.")),
  });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 401);
  assertEquals((await res.json()).error, "Sign in required.");
  assertEquals(calls.rateLimit.length, 0);
  assertEquals(calls.fetch.length, 0);
});

Deno.test("unexpected auth failure -> 500 with a generic message", async () => {
  const { deps, calls } = makeDeps({
    verifyUser: () => Promise.reject(new Error("FIREBASE_PROJECT_ID secret is not set.")),
  });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 500);
  assertEquals((await res.json()).error, "Internal error.");
  assertEquals(calls.fetch.length, 0);
});

Deno.test("unverified email -> 403 and nothing billable runs", async () => {
  const { deps, calls } = makeDeps({
    verifyUser: () => Promise.resolve({ uid: "u", emailVerified: false }),
  });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 403);
  assertStringIncludes((await res.json()).error, "verify your email");
  assertEquals(calls.rateLimit.length, 0);
  assertEquals(calls.fetch.length, 0);
});

// ---------------------------------------------------------------------------
// Size limits
// ---------------------------------------------------------------------------

Deno.test("declared Content-Length over the cap -> 413 before reading the body", async () => {
  const { deps, calls } = makeDeps();
  const res = await createHandler(deps)(
    post("{}", { "Content-Length": String(MAX_BODY_BYTES + 1) }),
  );
  assertEquals(res.status, 413);
  await res.body?.cancel();
  assertEquals(calls.rateLimit.length, 0);
});

Deno.test("streamed body over the cap (no Content-Length) -> 413", async () => {
  const { deps, calls } = makeDeps();
  const chunk = new Uint8Array(256 * 1024).fill(0x41);
  let sent = 0;
  const stream = new ReadableStream<Uint8Array>({
    pull(controller) {
      if (sent > MAX_BODY_BYTES) return controller.close();
      sent += chunk.byteLength;
      controller.enqueue(chunk);
    },
  });
  const req = new Request("http://x", {
    method: "POST",
    headers: { Authorization: "Bearer t" },
    body: stream,
  });
  const res = await createHandler(deps)(req);
  assertEquals(res.status, 413);
  await res.body?.cancel();
  assertEquals(calls.rateLimit.length, 0);
});

Deno.test("decoded audio over MAX_AUDIO_BYTES -> 413", async () => {
  const { deps, calls } = makeDeps();
  const big = toBase64(m4a(MAX_AUDIO_BYTES + 3));
  const res = await createHandler(deps)(post({ audio: big, mimeType: "audio/aac" }));
  assertEquals(res.status, 413);
  await res.body?.cancel();
  assertEquals(calls.rateLimit.length, 0);
});

Deno.test("audio under MIN_AUDIO_BYTES -> 400", async () => {
  const { deps } = makeDeps();
  const res = await createHandler(deps)(
    post({ audio: toBase64(m4a(512)), mimeType: "audio/aac" }),
  );
  assertEquals(res.status, 400);
  await res.body?.cancel();
});

// ---------------------------------------------------------------------------
// Payload validation
// ---------------------------------------------------------------------------

Deno.test("malformed JSON -> 400", async () => {
  const { deps } = makeDeps();
  const res = await createHandler(deps)(post("{not json"));
  assertEquals(res.status, 400);
  await res.body?.cancel();
});

Deno.test("missing fields -> 400", async () => {
  const { deps } = makeDeps();
  const res = await createHandler(deps)(post({ mimeType: "audio/aac" }));
  assertEquals(res.status, 400);
  await res.body?.cancel();
});

Deno.test("disallowed MIME type -> 415", async () => {
  const { deps, calls } = makeDeps();
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "image/png" }));
  assertEquals(res.status, 415);
  await res.body?.cancel();
  assertEquals(calls.fetch.length, 0);
});

Deno.test("non-base64 audio -> 400", async () => {
  const { deps } = makeDeps();
  const res = await createHandler(deps)(post({ audio: "not*base64!", mimeType: "audio/aac" }));
  assertEquals(res.status, 400);
  await res.body?.cancel();
});

Deno.test("non-audio bytes under an audio MIME type -> 415", async () => {
  const { deps, calls } = makeDeps();
  const png = new Uint8Array(4096);
  png.set([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a], 0);
  const res = await createHandler(deps)(post({ audio: toBase64(png), mimeType: "audio/aac" }));
  assertEquals(res.status, 415);
  await res.body?.cancel();
  assertEquals(calls.fetch.length, 0);
});

// ---------------------------------------------------------------------------
// Rate limiting
// ---------------------------------------------------------------------------

Deno.test("rate limit exceeded -> 429 with Retry-After, Gemini not called", async () => {
  const { deps, calls } = makeDeps({
    consumeRateLimit: () => Promise.resolve({ allowed: false, remaining: 0, retryAfterSeconds: 120 }),
  });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 429);
  assertEquals(res.headers.get("Retry-After"), "120");
  await res.body?.cancel();
  assertEquals(calls.fetch.length, 0);
});

Deno.test("rate limiter unavailable -> fails closed with 503, Gemini not called", async () => {
  const { deps, calls } = makeDeps({
    consumeRateLimit: () => Promise.reject(new Error("404 function not found")),
  });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 503);
  const body = await res.json();
  assert(!JSON.stringify(body).includes("404"), "internal detail leaked");
  assertEquals(calls.fetch.length, 0);
});

Deno.test("limiter is keyed by the verified uid, never client input", async () => {
  const { deps, calls } = makeDeps({
    verifyUser: () => Promise.resolve({ uid: "token-uid", emailVerified: true }),
  });
  const res = await createHandler(deps)(
    post({ audio: VALID_AUDIO, mimeType: "audio/aac", uid: "someone-else" }),
  );
  assertEquals(res.status, 200);
  await res.body?.cancel();
  assertEquals(calls.rateLimit.map((c) => c.subject), RATE_LIMITS.map(() => "token-uid"));
  assertEquals(calls.rateLimit.map((c) => c.bucket), RATE_LIMITS.map((l) => l.bucket));
});

// ---------------------------------------------------------------------------
// Gemini relay
// ---------------------------------------------------------------------------

Deno.test("success returns parsed extraction; API key sent in header, not URL", async () => {
  const { deps, calls } = makeDeps();
  const res = await createHandler(deps)(
    post({ audio: VALID_AUDIO, mimeType: "Audio/AAC; codecs=mp4a" }),
  );
  assertEquals(res.status, 200);
  assertEquals((await res.json()).amount, 500);

  assertEquals(calls.fetch.length, 1);
  const { url, init } = calls.fetch[0];
  assert(!url.includes("test-gemini-key"), "API key must not be in the URL");
  assertEquals((init?.headers as Record<string, string>)["x-goog-api-key"], "test-gemini-key");
  const sent = JSON.parse(String(init?.body));
  assertEquals(sent.contents[0].parts[0].inlineData.mimeType, "audio/aac");
});

Deno.test("all models failing -> 502 without leaking upstream details", async () => {
  const { deps, calls } = makeDeps({
    fetch: () => Promise.resolve(new Response("INTERNAL upstream secret detail", { status: 500 })),
  });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 502);
  const text = await res.text();
  assert(!text.includes("upstream secret detail"));
  assertEquals(calls.fetch.length, 2); // tried each model once
});

Deno.test("falls back to the next model when the first returns no usable JSON", async () => {
  let n = 0;
  const { deps } = makeDeps({
    fetch: () =>
      Promise.resolve(
        n++ === 0
          ? new Response(JSON.stringify({ candidates: [] }), { status: 200 })
          : geminiOk({ amount: 42 }),
      ),
  });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 200);
  assertEquals((await res.json()).amount, 42);
});

Deno.test("missing GEMINI_API_KEY -> 500 with a generic message", async () => {
  const { deps, calls } = makeDeps({ getGeminiApiKey: () => undefined });
  const res = await createHandler(deps)(post({ audio: VALID_AUDIO, mimeType: "audio/aac" }));
  assertEquals(res.status, 500);
  assert(!(await res.text()).includes("GEMINI_API_KEY"));
  assertEquals(calls.fetch.length, 0);
});

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Deno.test("normalizeMimeType", () => {
  assertEquals(normalizeMimeType("Audio/Ogg; codecs=opus"), "audio/ogg");
  assertEquals(normalizeMimeType(" audio/aac "), "audio/aac");
});

Deno.test("base64DecodedLength matches real decoding", () => {
  for (const n of [1024, 1025, 1026, 1027]) {
    assertEquals(base64DecodedLength(toBase64(new Uint8Array(n))), n);
  }
});

Deno.test("looksLikeAudio recognises supported containers only", () => {
  const pad = (head: number[]) => {
    const b = new Uint8Array(16);
    b.set(head);
    return b;
  };
  const ascii = (s: string) => [...new TextEncoder().encode(s)];
  assert(looksLikeAudio(m4a(16)));
  assert(looksLikeAudio(pad([0xff, 0xf1, 0x50, 0x80]))); // ADTS
  assert(looksLikeAudio(pad(ascii("OggS"))));
  assert(looksLikeAudio(pad([0x1a, 0x45, 0xdf, 0xa3]))); // WebM
  assert(!looksLikeAudio(pad([0x89, 0x50, 0x4e, 0x47]))); // PNG
  assert(!looksLikeAudio(pad(ascii("%PDF-1.7"))));
  assert(!looksLikeAudio(new Uint8Array(4)));
});
