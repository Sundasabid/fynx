// Run: deno test --allow-env supabase/functions/_shared/rate-limit_test.ts

import { assertEquals, assertRejects } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { consumeRateLimit, RateLimitUnavailableError } from "./rate-limit.ts";

function withEnv(vars: Record<string, string | undefined>, fn: () => Promise<void>) {
  return async () => {
    const prev: Record<string, string | undefined> = {};
    for (const [k, v] of Object.entries(vars)) {
      prev[k] = Deno.env.get(k);
      if (v === undefined) Deno.env.delete(k);
      else Deno.env.set(k, v);
    }
    try {
      await fn();
    } finally {
      for (const [k, v] of Object.entries(prev)) {
        if (v === undefined) Deno.env.delete(k);
        else Deno.env.set(k, v);
      }
    }
  };
}

const ENV = { SUPABASE_URL: "https://proj.supabase.co", SUPABASE_SERVICE_ROLE_KEY: "service-key" };

Deno.test(
  "calls the service-role-only RPC and maps its row",
  withEnv(ENV, async () => {
    const calls: Array<{ url: string; init?: RequestInit }> = [];
    const fakeFetch: typeof fetch = (input, init) => {
      calls.push({ url: String(input), init });
      return Promise.resolve(
        new Response(JSON.stringify([{ allowed: false, remaining: 0, retry_after_seconds: 42 }]), {
          status: 200,
        }),
      );
    };

    const d = await consumeRateLimit("uid-1", "voice_extract:hour", 30, 3600, fakeFetch);
    assertEquals(d, { allowed: false, remaining: 0, retryAfterSeconds: 42 });

    assertEquals(calls.length, 1);
    assertEquals(calls[0].url, "https://proj.supabase.co/rest/v1/rpc/consume_rate_limit");
    const headers = calls[0].init!.headers as Record<string, string>;
    assertEquals(headers.Authorization, "Bearer service-key");
    assertEquals(JSON.parse(String(calls[0].init!.body)), {
      p_subject: "uid-1",
      p_bucket: "voice_extract:hour",
      p_max: 30,
      p_window_seconds: 3600,
    });
  }),
);

Deno.test(
  "throws RateLimitUnavailableError when the RPC is missing (migration not applied)",
  withEnv(ENV, async () => {
    const fakeFetch: typeof fetch = () =>
      Promise.resolve(new Response('{"code":"PGRST202"}', { status: 404 }));
    await assertRejects(
      () => consumeRateLimit("u", "b", 1, 60, fakeFetch),
      RateLimitUnavailableError,
    );
  }),
);

Deno.test(
  "throws RateLimitUnavailableError on network failure",
  withEnv(ENV, async () => {
    const fakeFetch: typeof fetch = () => Promise.reject(new TypeError("connection refused"));
    await assertRejects(
      () => consumeRateLimit("u", "b", 1, 60, fakeFetch),
      RateLimitUnavailableError,
    );
  }),
);

Deno.test(
  "throws RateLimitUnavailableError on an unexpected response shape",
  withEnv(ENV, async () => {
    const fakeFetch: typeof fetch = () => Promise.resolve(new Response("[]", { status: 200 }));
    await assertRejects(
      () => consumeRateLimit("u", "b", 1, 60, fakeFetch),
      RateLimitUnavailableError,
    );
  }),
);

Deno.test(
  "throws RateLimitUnavailableError when not configured",
  withEnv({ SUPABASE_URL: undefined, SUPABASE_SERVICE_ROLE_KEY: undefined }, async () => {
    await assertRejects(
      () => consumeRateLimit("u", "b", 1, 60, () => Promise.reject(new Error("unreachable"))),
      RateLimitUnavailableError,
    );
  }),
);
