import { Test } from '@nestjs/testing';
import { PrismaService } from '../prisma/prisma.service';
import { AiValidationService } from './ai-validation.service';

/**
 * Audit H4: the receipt and SMS paths used to pass `jsonDecode`'s output
 * straight into a transaction. These are the checks that stop a model's bad
 * guess from becoming a figure in someone's ledger.
 *
 * Every case asserts a *rejection*, not a correction. Clamping an amount or
 * substituting a default category would write something wrong while looking
 * like it worked, which is worse than refusing.
 */
describe('AiValidationService', () => {
  let service: AiValidationService;
  let findFirst: jest.Mock;

  const valid = {
    merchant: 'Corner Store',
    category: 'Dining',
    amountMinor: 123456,
    dateTime: '2026-12-20T10:00:00.000Z',
    isIncome: false,
  };

  beforeEach(async () => {
    findFirst = jest.fn().mockResolvedValue({ name: 'Dining' });

    const module = await Test.createTestingModule({
      providers: [
        AiValidationService,
        { provide: PrismaService, useValue: { category: { findFirst } } },
      ],
    }).compile();

    service = module.get(AiValidationService);
  });

  const check = (overrides: Record<string, unknown>) =>
    service.checkExtraction('user-1', { ...valid, ...overrides });

  it('accepts a well-formed record', async () => {
    const outcome = await check({});

    expect(outcome.ok).toBe(true);
    if (outcome.ok) {
      expect(outcome.record.amountMinor).toBe(123456);
      expect(outcome.record.merchant).toBe('Corner Store');
    }
  });

  describe('amount', () => {
    it.each([
      ['a decimal', 12.5],
      ['NaN', Number.NaN],
      ['Infinity', Number.POSITIVE_INFINITY],
      ['a string', '1500'],
      ['nothing at all', undefined],
    ])('refuses %s', async (_label, amountMinor) => {
      const outcome = await check({ amountMinor });

      expect(outcome.ok).toBe(false);
      if (!outcome.ok) {
        expect(outcome.problems.join(' ')).toContain('amount');
      }
    });

    it('refuses zero and negatives', async () => {
      expect((await check({ amountMinor: 0 })).ok).toBe(false);
      expect((await check({ amountMinor: -500 })).ok).toBe(false);
    });

    it('refuses an implausibly large amount', async () => {
      // A misread decimal point is the usual cause: 1,234.56 read as
      // 123456789012 rather than 123456.
      const outcome = await check({ amountMinor: 999_999_999_999 });

      expect(outcome.ok).toBe(false);
    });
  });

  describe('category', () => {
    it("refuses one the user does not have", async () => {
      findFirst.mockResolvedValue(null);

      const outcome = await check({ category: 'Groceries & Household' });

      expect(outcome.ok).toBe(false);
      if (!outcome.ok) {
        expect(outcome.problems.join(' ')).toContain('not one of yours');
      }
    });

    it("keeps the user's own spelling, not the model's", async () => {
      // The model answered 'dining'; the account calls it 'Dining'.
      findFirst.mockResolvedValue({ name: 'Dining' });

      const outcome = await check({ category: 'dining' });

      expect(outcome.ok).toBe(true);
      if (outcome.ok) expect(outcome.record.category).toBe('Dining');
    });

    it('refuses an empty category', async () => {
      expect((await check({ category: '   ' })).ok).toBe(false);
    });

    it('looks the category up against this user only', async () => {
      await check({});

      expect(findFirst).toHaveBeenCalledWith(
        expect.objectContaining({
          where: expect.objectContaining({ userId: 'user-1' }),
        }),
      );
    });
  });

  describe('date', () => {
    it('refuses an unparseable date', async () => {
      expect((await check({ dateTime: 'last Tuesday' })).ok).toBe(false);
    });

    it('refuses a date before the app could have existed', async () => {
      expect((await check({ dateTime: '1998-01-01T00:00:00.000Z' })).ok).toBe(
        false,
      );
    });

    it('refuses a date in the future', async () => {
      const nextYear = new Date(Date.now() + 400 * 86_400_000).toISOString();

      expect((await check({ dateTime: nextYear })).ok).toBe(false);
    });

    it('allows a little slack for clock skew', async () => {
      const soon = new Date(Date.now() + 60_000).toISOString();

      expect((await check({ dateTime: soon })).ok).toBe(true);
    });
  });

  describe('merchant', () => {
    it('refuses a missing merchant', async () => {
      expect((await check({ merchant: '' })).ok).toBe(false);
    });

    it('clips an absurdly long one rather than refusing it', async () => {
      // Length is not a correctness problem, so it is trimmed, not rejected.
      const outcome = await check({ merchant: 'A'.repeat(500) });

      expect(outcome.ok).toBe(true);
      if (outcome.ok) expect(outcome.record.merchant).toHaveLength(200);
    });
  });

  it('reports every problem at once, not just the first', async () => {
    findFirst.mockResolvedValue(null);

    const outcome = await check({
      amountMinor: -1,
      category: 'Nope',
      dateTime: 'nonsense',
      merchant: '',
    });

    expect(outcome.ok).toBe(false);
    if (!outcome.ok) expect(outcome.problems.length).toBeGreaterThanOrEqual(4);
  });

  /**
   * A voice note is reviewed by the person before anything is written, so it
   * is checked differently: strict on the amount, forgiving about everything
   * the review screen lets them fix. These tests pin that difference, because
   * loosening the amount here would be the easy mistake.
   */
  describe('checkVoiceNote', () => {
    const heard = {
      transcript: 'paanch sou ka khana khaya',
      amountMinor: 50000,
      merchant: 'Student Biryani',
      category: 'dining',
      paymentMethod: 'easypaisa',
      dateTime: '2026-12-20T10:00:00.000Z',
      isIncome: false,
      notes: null,
      confidence: 0.9,
    };

    const voice = (overrides: Record<string, unknown> = {}) =>
      service.checkVoiceNote('user-1', { ...heard, ...overrides });

    it('accepts what was heard and keeps the user\'s spelling of the category', async () => {
      const outcome = await voice();

      expect(outcome.ok).toBe(true);
      if (outcome.ok) {
        expect(outcome.record.amountMinor).toBe(50000);
        expect(outcome.record.category).toBe('Dining');
        expect(outcome.record.paymentMethod).toBe('easypaisa');
      }
    });

    it.each([
      ['a decimal', 12.5],
      ['NaN', Number.NaN],
      ['a string', '50000'],
      ['nothing at all', undefined],
      ['zero', 0],
      ['a negative', -500],
      ['an implausible figure', 999_999_999_999],
    ])('refuses %s as an amount, the one field it will not guess', async (
      _label,
      amountMinor,
    ) => {
      expect((await voice({ amountMinor })).ok).toBe(false);
    });

    it('drops a category the user does not have instead of refusing', async () => {
      // The review screen asks them to pick one, so throwing away a paid
      // transcription over the model's wording would help nobody.
      findFirst.mockResolvedValue(null);

      const outcome = await voice({ category: 'Groceries & Household' });

      expect(outcome.ok).toBe(true);
      if (outcome.ok) expect(outcome.record.category).toBeNull();
    });

    it('never creates a category by naming one', async () => {
      findFirst.mockResolvedValue(null);

      await voice({ category: 'Invented' });

      expect(findFirst).toHaveBeenCalled();
    });

    it('leaves a missing merchant null rather than refusing', async () => {
      const outcome = await voice({ merchant: undefined });

      expect(outcome.ok).toBe(true);
      if (outcome.ok) expect(outcome.record.merchant).toBeNull();
    });

    it('leaves out a date that was never said', async () => {
      const outcome = await voice({ dateTime: undefined });

      expect(outcome.ok).toBe(true);
      if (outcome.ok) expect(outcome.record.dateTime).toBeNull();
    });

    it('drops a date that makes no sense, keeping the rest', async () => {
      const outcome = await voice({ dateTime: '1998-01-01T00:00:00.000Z' });

      expect(outcome.ok).toBe(true);
      if (outcome.ok) {
        expect(outcome.record.dateTime).toBeNull();
        expect(outcome.record.amountMinor).toBe(50000);
      }
    });

    it('clamps confidence into 0..1 and defaults a missing one to zero', async () => {
      const high = await voice({ confidence: 4.2 });
      const absent = await voice({ confidence: undefined });

      expect(high.ok && high.record.confidence).toBe(1);
      expect(absent.ok && absent.record.confidence).toBe(0);
    });

    it('clips a runaway transcript', async () => {
      const outcome = await voice({ transcript: 'x'.repeat(5000) });

      expect(outcome.ok).toBe(true);
      if (outcome.ok) expect(outcome.record.transcript).toHaveLength(2000);
    });
  });
});
