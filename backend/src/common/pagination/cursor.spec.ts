import { BadRequestException } from '@nestjs/common';
import { buildPage, decodeCursor, encodeCursor } from './cursor';

/**
 * The cursor is the one piece of the pagination contract the app depends on
 * exactly: `hasNextPage` is `nextCursor != null`, so getting the boundary
 * wrong either spins the list forever or truncates it silently.
 */
describe('cursor', () => {
  describe('encode and decode', () => {
    it('round-trips a key and an id', () => {
      const cursor = { key: '2026-12-20T10:00:00.000Z', id: 'abc-123' };

      expect(decodeCursor(encodeCursor(cursor))).toEqual(cursor);
    });

    it('survives a key that itself contains the separator', () => {
      // The chat session cursor packs two keys as "1:2026-...", and the split
      // is on the *last* separator for exactly this reason.
      const cursor = { key: '1:2026-12-20T10:00:00.000Z', id: 'abc-123' };

      expect(decodeCursor(encodeCursor(cursor))).toEqual(cursor);
    });

    it('reads a missing cursor as the first page', () => {
      expect(decodeCursor(undefined)).toBeNull();
      expect(decodeCursor('')).toBeNull();
    });

    it('refuses a malformed cursor rather than serving an empty page', () => {
      const notACursor = Buffer.from('no separator here').toString('base64url');

      expect(() => decodeCursor(notACursor)).toThrow(BadRequestException);
    });

    it('refuses a cursor with an empty half', () => {
      const emptyId = Buffer.from('2026-12-20|').toString('base64url');

      expect(() => decodeCursor(emptyId)).toThrow(BadRequestException);
    });
  });

  describe('buildPage', () => {
    const keyOf = (row: { id: string; at: string }) => ({
      key: row.at,
      id: row.id,
    });

    const rows = (count: number) =>
      Array.from({ length: count }, (_, index) => ({
        id: `id-${index}`,
        at: `2026-12-${String(index + 1).padStart(2, '0')}`,
      }));

    it('drops the extra row and points at it', () => {
      // 21 rows came back for a limit of 20: the 21st exists only to prove
      // there is a next page.
      const page = buildPage(rows(21), 20, keyOf);

      expect(page.items).toHaveLength(20);
      expect(page.nextCursor).not.toBeNull();
      expect(decodeCursor(page.nextCursor!)).toEqual({
        key: '2026-12-20',
        id: 'id-19',
      });
    });

    it('has no cursor when the page is not full', () => {
      const page = buildPage(rows(6), 20, keyOf);

      expect(page.items).toHaveLength(6);
      expect(page.nextCursor).toBeNull();
    });

    it('has no cursor when the page is exactly full', () => {
      // The boundary that matters: 20 rows for a limit of 20 means the table
      // ended, because a 21st would have come back.
      const page = buildPage(rows(20), 20, keyOf);

      expect(page.items).toHaveLength(20);
      expect(page.nextCursor).toBeNull();
    });

    it('has no cursor for an empty result', () => {
      const page = buildPage([], 20, keyOf);

      expect(page.items).toEqual([]);
      expect(page.nextCursor).toBeNull();
    });

    it('points at the last kept row, not the extra one', () => {
      const page = buildPage(rows(4), 3, keyOf);

      expect(page.items.at(-1)?.id).toBe('id-2');
      expect(decodeCursor(page.nextCursor!)?.id).toBe('id-2');
    });
  });
});
