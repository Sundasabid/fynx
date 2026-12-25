import { parseDuration } from './tokens.service';

describe('parseDuration', () => {
  it('reads the units the config uses', () => {
    expect(parseDuration('30s')).toBe(30_000);
    expect(parseDuration('15m')).toBe(900_000);
    expect(parseDuration('12h')).toBe(43_200_000);
    expect(parseDuration('30d')).toBe(2_592_000_000);
  });

  it('ignores surrounding whitespace', () => {
    expect(parseDuration('  7d ')).toBe(604_800_000);
  });

  it('throws on anything it cannot read', () => {
    // Better at startup than a token that silently expires immediately, or
    // never.
    expect(() => parseDuration('15 minutes')).toThrow();
    expect(() => parseDuration('15')).toThrow();
    expect(() => parseDuration('m15')).toThrow();
    expect(() => parseDuration('')).toThrow();
  });
});
