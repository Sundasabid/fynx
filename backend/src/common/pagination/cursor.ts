import { BadRequestException } from '@nestjs/common';

/**
 * A keyset cursor: the sort key of the last row returned, plus its id as the
 * tie-breaker.
 *
 * The id matters. Transactions share timestamps — a bulk SMS import can write
 * a dozen rows with the same `dateTime` — so ordering by the sort key alone
 * is not a total order, and a cursor over a non-total order drops or repeats
 * rows at the page boundary.
 *
 * Base64url-encoded so it survives a query string, and treated as opaque by
 * the client, which lets the encoding change without an app release.
 */
export interface Cursor {
  /** ISO-8601 for a timestamp key, or the raw string for a text key. */
  key: string;
  id: string;
}

export function encodeCursor(cursor: Cursor): string {
  return Buffer.from(`${cursor.key}|${cursor.id}`, 'utf8').toString('base64url');
}

export function decodeCursor(raw: string | undefined): Cursor | null {
  if (!raw) return null;

  const decoded = Buffer.from(raw, 'base64url').toString('utf8');
  const separator = decoded.lastIndexOf('|');
  if (separator <= 0) {
    // A malformed cursor is the caller's mistake, not a server error: say so
    // with a 400 rather than letting it become a confusing empty page.
    throw new BadRequestException('Invalid cursor');
  }

  const key = decoded.slice(0, separator);
  const id = decoded.slice(separator + 1);
  if (!key || !id) throw new BadRequestException('Invalid cursor');

  return { key, id };
}

/**
 * Builds the page from one row more than was asked for.
 *
 * Fetching `limit + 1` is how `nextCursor` can be null exactly on the last
 * page: if the extra row came back there is more to read, and if it did not,
 * there is not. Counting the whole table to answer the same question would
 * cost a scan per page.
 */
export function buildPage<T>(
  rows: T[],
  limit: number,
  keyOf: (row: T) => { key: string; id: string },
): { items: T[]; nextCursor: string | null } {
  const hasMore = rows.length > limit;
  const items = hasMore ? rows.slice(0, limit) : rows;
  const last = items.at(-1);

  return {
    items,
    nextCursor: hasMore && last ? encodeCursor(keyOf(last)) : null,
  };
}
