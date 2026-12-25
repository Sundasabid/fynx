import {
  MAX_AMOUNT_MINOR,
  isValidAmountMinor,
  serializeBigInt,
} from './money';

describe('money', () => {
  describe('isValidAmountMinor', () => {
    it('accepts a whole number of paise', () => {
      expect(isValidAmountMinor(1500)).toBe(true);
      expect(isValidAmountMinor(0)).toBe(true);
    });

    it('refuses a decimal', () => {
      // The whole point of minor units: 12.50 is not a count of paise, and
      // accepting it would put the rounding back.
      expect(isValidAmountMinor(12.5)).toBe(false);
    });

    it('refuses NaN and Infinity', () => {
      // How a model's "N/A" arrives after a JSON round trip.
      expect(isValidAmountMinor(Number.NaN)).toBe(false);
      expect(isValidAmountMinor(Number.POSITIVE_INFINITY)).toBe(false);
    });

    it('refuses a negative amount', () => {
      expect(isValidAmountMinor(-1)).toBe(false);
    });

    it('refuses anything past the cap', () => {
      expect(isValidAmountMinor(Number(MAX_AMOUNT_MINOR))).toBe(true);
      expect(isValidAmountMinor(Number(MAX_AMOUNT_MINOR) + 100)).toBe(false);
    });

    it('refuses a value that is not a number at all', () => {
      expect(isValidAmountMinor('1500')).toBe(false);
      expect(isValidAmountMinor(null)).toBe(false);
      expect(isValidAmountMinor(undefined)).toBe(false);
    });
  });

  describe('serializeBigInt', () => {
    it('converts a BigInt so JSON.stringify does not throw', () => {
      // Without this every money field would crash the response, because
      // JSON.stringify refuses a BigInt rather than guessing.
      expect(() => JSON.stringify({ amountMinor: 1500n })).toThrow();
      expect(() =>
        JSON.stringify(serializeBigInt({ amountMinor: 1500n })),
      ).not.toThrow();
    });

    it('keeps the value exact up to the cap', () => {
      const converted = serializeBigInt({ amountMinor: MAX_AMOUNT_MINOR });

      expect(converted.amountMinor).toBe(100_000_000_000);
      expect(Number.isSafeInteger(converted.amountMinor)).toBe(true);
    });

    it('reaches into arrays and nested objects', () => {
      const result = serializeBigInt({
        items: [{ amountMinor: 1n }, { amountMinor: 2n }],
        totals: { byCategory: { food: 300n } },
      });

      expect(result).toEqual({
        items: [{ amountMinor: 1 }, { amountMinor: 2 }],
        totals: { byCategory: { food: 300 } },
      });
    });

    it('leaves dates alone', () => {
      // A Date is an object, so a naive walk would flatten it into {}.
      const date = new Date('2026-12-25T00:00:00.000Z');

      expect(serializeBigInt({ at: date }).at).toBe(date);
    });

    it('leaves everything else as it is', () => {
      expect(serializeBigInt({ a: 'x', b: 1, c: true, d: null })).toEqual({
        a: 'x',
        b: 1,
        c: true,
        d: null,
      });
    });
  });
});
