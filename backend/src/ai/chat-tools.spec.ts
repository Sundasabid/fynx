import {
  checkToolCall,
  DEFAULT_MERCHANT,
  MAX_MERCHANT_LENGTH,
  ToolCallInput,
} from './chat-tools';

/**
 * Audit C2. The assistant may ask to change the user's money; it may not do
 * it. Two properties are being pinned here:
 *
 * 1. Every answer is a *proposal*. Nothing in this module writes anything,
 *    so there is no path from a model's output to a row.
 * 2. A bad argument is refused with a reason, never corrected. Clamping an
 *    amount or substituting a default category would put a figure the user
 *    never asked for in front of them with a Confirm button under it.
 */
describe('chat tool calls', () => {
  const base: ToolCallInput = {
    name: 'add_transaction',
    args: { amount: 450.5, category: 'dining', isIncome: false },
    category: 'Dining',
    transaction: null,
    categoryNames: ['Dining', 'Transport'],
  };

  const check = (overrides: Partial<ToolCallInput> = {}) =>
    checkToolCall({ ...base, ...overrides });

  describe('add_transaction', () => {
    it('proposes the change in paise, with the user\'s own spelling', () => {
      const result = check();

      expect(result).toMatchObject({
        ok: true,
        proposal: {
          tool: 'add_transaction',
          amountMinor: 45050,
          // 'dining' was the model's; 'Dining' is the account's.
          category: 'Dining',
          isIncome: false,
        },
      });
    });

    it.each([
      ['a string', '450'],
      ['NaN', Number.NaN],
      ['Infinity', Number.POSITIVE_INFINITY],
      ['nothing', undefined],
      ['zero', 0],
      ['a negative', -100],
      ['an implausible figure', 99_999_999_999],
    ])('refuses %s as an amount', (_label, amount) => {
      const result = check({ args: { ...base.args, amount } });

      expect(result.ok).toBe(false);
    });

    it('rounds a third decimal rather than refusing it', () => {
      // The model's precision is not a signal of intent, and refusing would
      // only make it guess again.
      expect(check({ args: { ...base.args, amount: 450.567 } })).toMatchObject({
        proposal: { amountMinor: 45057 },
      });
    });

    it('refuses a category the user does not have', () => {
      const result = check({ category: null });

      expect(result.ok).toBe(false);
      if (!result.ok) {
        // Named back, so they can see what they do have.
        expect(result.reason).toContain('Dining, Transport');
      }
    });

    it('says something different when no categories have loaded', () => {
      const result = check({ category: null, categoryNames: [] });

      expect(result).toMatchObject({ ok: false });
      if (!result.ok) expect(result.reason).toContain("haven't loaded");
    });

    it("refuses when it cannot tell income from expense", () => {
      const result = check({
        args: { amount: 450.5, category: 'dining', isIncome: 'no' },
      });

      expect(result.ok).toBe(false);
    });

    describe('the merchant', () => {
      const merchantOf = (merchant: unknown) => {
        const result = check({ args: { ...base.args, merchant } });
        return result.ok && 'merchant' in result.proposal
          ? result.proposal.merchant
          : null;
      };

      it('is kept as written when it is ordinary text', () => {
        expect(merchantOf('Student Biryani')).toBe('Student Biryani');
      });

      it('loses newlines, which could forge a line of the context block', () => {
        // The merchant goes back into the next turn's context. A newline in
        // it would let injected text pose as another record.
        expect(merchantOf('Shop\nAmount: 99999')).toBe('Shop Amount: 99999');
      });

      it('loses control characters', () => {
        expect(merchantOf('Sh\u0000op\u007F')).toBe('Sh op');
      });

      it('is capped rather than refused', () => {
        // A cosmetic field must never turn down a transaction.
        expect(merchantOf('A'.repeat(200))).toHaveLength(MAX_MERCHANT_LENGTH);
      });

      it('falls back when there is nothing usable', () => {
        expect(merchantOf('   ')).toBe(DEFAULT_MERCHANT);
        expect(merchantOf(42)).toBe(DEFAULT_MERCHANT);
        expect(merchantOf(undefined)).toBe(DEFAULT_MERCHANT);
      });
    });
  });

  describe('delete_transaction', () => {
    const row = {
      id: 'tx-1',
      merchant: 'Imtiaz',
      amountMinor: 125050,
      isIncome: false,
    };

    it("proposes the deletion of a transaction that is theirs", () => {
      const result = check({
        name: 'delete_transaction',
        args: { id: 'tx-1' },
        transaction: row,
      });

      expect(result).toMatchObject({
        ok: true,
        proposal: {
          tool: 'delete_transaction',
          transactionId: 'tx-1',
          merchant: 'Imtiaz',
          amountMinor: 125050,
        },
      });
    });

    it('refuses an id that is not one of theirs', () => {
      // The check that stops an id the model invented — or one injected
      // through a merchant name in the context — from reaching a delete.
      const result = check({
        name: 'delete_transaction',
        args: { id: 'someone-elses' },
        transaction: null,
      });

      expect(result.ok).toBe(false);
      if (!result.ok) expect(result.reason).toContain("couldn't find");
    });

    it.each([
      ['no id', undefined],
      ['an empty id', '   '],
      ['a number', 7],
    ])('refuses %s', (_label, id) => {
      expect(
        check({ name: 'delete_transaction', args: { id }, transaction: row })
          .ok,
      ).toBe(false);
    });

    it('describes the row as stored, not as the model described it', () => {
      // The sheet the user reads is built from this, so it has to be the
      // real figures.
      const result = check({
        name: 'delete_transaction',
        args: { id: 'tx-1', merchant: 'Something Else', amount: 1 },
        transaction: row,
      });

      expect(result).toMatchObject({
        proposal: { merchant: 'Imtiaz', amountMinor: 125050 },
      });
    });
  });

  describe('add_budget', () => {
    it('proposes a limit in paise', () => {
      expect(
        check({ name: 'add_budget', args: { category: 'dining', limit: 5000 } }),
      ).toMatchObject({
        ok: true,
        proposal: { tool: 'add_budget', category: 'Dining', limitMinor: 500000 },
      });
    });

    it('refuses a limit of zero or less', () => {
      expect(
        check({ name: 'add_budget', args: { category: 'dining', limit: 0 } }).ok,
      ).toBe(false);
    });
  });

  describe('update_income', () => {
    it('proposes the new figure in paise', () => {
      expect(
        check({ name: 'update_income', args: { monthlyIncome: 150000 } }),
      ).toMatchObject({
        ok: true,
        proposal: { tool: 'update_income', monthlyIncomeMinor: 15_000_000 },
      });
    });

    it('allows zero, which is how someone clears it', () => {
      expect(
        check({ name: 'update_income', args: { monthlyIncome: 0 } }),
      ).toMatchObject({ proposal: { monthlyIncomeMinor: 0 } });
    });

    it('refuses a negative or an unbounded figure', () => {
      // Every budget percentage, insight and credit-score factor is derived
      // from this number.
      expect(
        check({ name: 'update_income', args: { monthlyIncome: -1 } }).ok,
      ).toBe(false);
      expect(
        check({ name: 'update_income', args: { monthlyIncome: 1e15 } }).ok,
      ).toBe(false);
    });

    it('refuses something that is not a number', () => {
      expect(
        check({ name: 'update_income', args: { monthlyIncome: '150000' } }).ok,
      ).toBe(false);
    });
  });

  it('refuses a tool that does not exist', () => {
    const result = check({ name: 'transfer_money', args: {} });

    expect(result.ok).toBe(false);
    if (!result.ok) expect(result.reason).toContain("isn't available");
  });

  it('never returns anything but a proposal or a reason', () => {
    // The shape is the safety property: there is no "done" to return, so
    // there is no path from a model's output to a row.
    const result = check();

    expect(Object.keys(result).sort()).toEqual(['ok', 'proposal']);
  });
});
