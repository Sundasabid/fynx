// Server-controlled per-user rate limiting backed by Supabase Postgres
// (see supabase/migrations/0003_server_rate_limits.sql). Counters live in
// a schema no client credential can reach; this module calls the
// service-role-only `consume_rate_limit` RPC through PostgREST.
//
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are injected into every Edge
// Function by the Supabase runtime. No extra secret is needed.

export interface RateLimitDecision {
  allowed: boolean;
  remaining: number;
  retryAfterSeconds: number;
}

/** Thrown when the limiter can't give an answer. Callers must fail closed. */
export class RateLimitUnavailableError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "RateLimitUnavailableError";
  }
}

export async function consumeRateLimit(
  subject: string,
  bucket: string,
  max: number,
  windowSeconds: number,
  fetchImpl: typeof fetch = fetch,
): Promise<RateLimitDecision> {
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) {
    throw new RateLimitUnavailableError("Rate limiter is not configured.");
  }

  let res: Response;
  try {
    res = await fetchImpl(`${url}/rest/v1/rpc/consume_rate_limit`, {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_subject: subject,
        p_bucket: bucket,
        p_max: max,
        p_window_seconds: windowSeconds,
      }),
    });
  } catch (err) {
    throw new RateLimitUnavailableError(`Rate limiter unreachable: ${err}`);
  }

  if (!res.ok) {
    // e.g. 404 when migration 0003 hasn't been applied yet.
    throw new RateLimitUnavailableError(
      `Rate limiter error: ${res.status} ${await res.text().catch(() => "")}`,
    );
  }

  const rows = await res.json().catch(() => null);
  const row = Array.isArray(rows) ? rows[0] : rows;
  if (!row || typeof row.allowed !== "boolean") {
    throw new RateLimitUnavailableError("Rate limiter returned an unexpected response.");
  }

  return {
    allowed: row.allowed,
    remaining: Number(row.remaining) || 0,
    retryAfterSeconds: Number(row.retry_after_seconds) || 0,
  };
}
