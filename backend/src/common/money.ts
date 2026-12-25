/**
 * Money is a whole number of minor units — paise, not rupees. `1500` is
 * PKR 15.00.
 *
 * Decided 2026-12-25, before any of this was built, because a finance app
 * must not carry floating-point rounding error: `0.1 + 0.2` is not `0.3` in
 * IEEE-754, and a ledger that adds thousands of such figures drifts.
 *
 * Postgres holds these as `bigint`, which Prisma surfaces as `BigInt`. JSON
 * has no BigInt, so they are serialised as plain integers on the way out
 * (see `serializeBigInt`) and validated as integers on the way in.
 */

/** The largest figure the API will accept: PKR 1,000,000,000.00. */
export const MAX_AMOUNT_MINOR = 100_000_000_000n;

export function isValidAmountMinor(value: unknown): value is number {
  return (
    typeof value === 'number' &&
    Number.isSafeInteger(value) &&
    value >= 0 &&
    BigInt(value) <= MAX_AMOUNT_MINOR
  );
}

/**
 * Recursively replaces every BigInt with a number, so a response can be
 * JSON-serialised at all — `JSON.stringify` throws on a BigInt rather than
 * guessing.
 *
 * Safe because MAX_AMOUNT_MINOR is far below Number.MAX_SAFE_INTEGER
 * (9,007,199,254,740,991): the largest amount this API accepts is about
 * 0.001% of what a double can hold exactly, so no precision is lost crossing
 * into JSON. The exactness that matters is in the database and in the
 * arithmetic, both of which stay integral.
 */
export function serializeBigInt<T>(value: T): T {
  if (typeof value === 'bigint') return Number(value) as unknown as T;
  if (Array.isArray(value)) {
    return value.map((item) => serializeBigInt(item)) as unknown as T;
  }
  if (value instanceof Date) return value;
  if (value !== null && typeof value === 'object') {
    const out: Record<string, unknown> = {};
    for (const [key, item] of Object.entries(value)) {
      out[key] = serializeBigInt(item);
    }
    return out as T;
  }
  return value;
}
