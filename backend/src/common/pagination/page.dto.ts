import { Type } from 'class-transformer';
import { IsInt, IsOptional, IsString, Max, Min } from 'class-validator';

export const PAGE_DEFAULT_LIMIT = 20;
export const PAGE_MAX_LIMIT = 50;

/**
 * The collections that are small by their nature — budgets, categories,
 * debts, vaults, subscriptions, planned purchases, challenges. They are
 * returned whole because every screen listing them also totals them, but
 * never unbounded.
 */
export const BOUNDED_COLLECTION_LIMIT = 200;

/**
 * Cursor pagination, matching `lib/core/pagination/paginated.dart` exactly.
 *
 * Keyset, never OFFSET: with OFFSET a row inserted while the user scrolls
 * shifts every later page, so items get skipped or repeated — which is the
 * whole reason the app asks for a cursor rather than a page number.
 */
export class PageQueryDto {
  /**
   * Opaque to the client: it is handed back verbatim. Encoded by
   * `encodeCursor`.
   */
  @IsOptional()
  @IsString()
  cursor?: string;

  /**
   * The app clamps this to 50 before sending; it is clamped again here,
   * because a client is not what enforces the cap.
   */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(PAGE_MAX_LIMIT)
  limit?: number;
}

export interface PageResult<T> {
  items: T[];
  /**
   * Null on the last page, and only then. The app derives `hasNextPage` from
   * this: a non-null cursor on an exhausted list spins forever, and a null
   * cursor while rows remain truncates the list silently.
   */
  nextCursor: string | null;
}

export function resolveLimit(limit?: number): number {
  if (limit === undefined) return PAGE_DEFAULT_LIMIT;
  return Math.min(Math.max(Math.trunc(limit), 1), PAGE_MAX_LIMIT);
}
