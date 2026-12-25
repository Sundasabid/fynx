import { MAX_AMOUNT_MINOR } from '../common/money';

/**
 * The four changes the assistant may ask for, and the rules every request is
 * checked against.
 *
 * **It may only ask.** Nothing here writes anything: a tool call becomes a
 * *proposal*, the app shows it with Confirm and Cancel, and on approval the
 * app calls the ordinary write endpoint. That is audit C2, and it is the
 * whole reason this file exists rather than a handler that does the work.
 *
 * Why it matters more than a confirmation dialog usually does: the chat
 * prompt carries the user's own transaction history, and merchant names in
 * that history come from AI-parsed SMS and receipts — text the user never
 * typed. A tool call is therefore reachable from text someone else wrote, so
 * "the model asked for it" is not consent, and neither is a request that
 * looks well formed.
 *
 * The rules mirror `AiActionValidator` in the app
 * (`lib/domain/usecases/chat/validate_ai_action.dart`) on purpose. Having
 * them on both sides is not duplication to remove: the app's copy describes
 * the proposal to the user, and this one is the copy a client cannot skip.
 */

/** What Gemini is told it may call. */
export const CHAT_TOOLS = [
  {
    name: 'add_transaction',
    description:
      'Propose adding one transaction to the user\'s ledger. Only call this ' +
      'when the user has clearly asked for it in their own message.',
    parameters: {
      type: 'OBJECT',
      properties: {
        amount: {
          type: 'NUMBER',
          description: 'In major units: 450.50 means four hundred and fifty rupees fifty paise.',
        },
        category: {
          type: 'STRING',
          description: "Exactly one of the user's own categories.",
        },
        isIncome: {
          type: 'BOOLEAN',
          description: 'True when money came in, false when it went out.',
        },
        merchant: { type: 'STRING', description: 'Who was paid, if said.' },
      },
      required: ['amount', 'category', 'isIncome'],
    },
  },
  {
    name: 'delete_transaction',
    description:
      "Propose deleting one of the user's transactions, by the id shown in " +
      'their recent activity.',
    parameters: {
      type: 'OBJECT',
      properties: {
        id: { type: 'STRING', description: 'The transaction id.' },
      },
      required: ['id'],
    },
  },
  {
    name: 'add_budget',
    description: 'Propose setting a monthly budget for one category.',
    parameters: {
      type: 'OBJECT',
      properties: {
        category: {
          type: 'STRING',
          description: "Exactly one of the user's own categories.",
        },
        limit: { type: 'NUMBER', description: 'Monthly limit in major units.' },
      },
      required: ['category', 'limit'],
    },
  },
  {
    name: 'update_income',
    description: "Propose changing the user's recorded monthly income.",
    parameters: {
      type: 'OBJECT',
      properties: {
        monthlyIncome: {
          type: 'NUMBER',
          description: 'Monthly income in major units. Zero clears it.',
        },
      },
      required: ['monthlyIncome'],
    },
  },
] as const;

/**
 * Monthly income is a larger quantity than one transaction, but still
 * bounded: an unbounded figure silently breaks every budget percentage,
 * insight and credit-score factor derived from it.
 */
export const MAX_INCOME_MINOR = 100_000_000n * 100n;

/** Merchant text is echoed back into the next prompt's context block. */
export const MAX_MERCHANT_LENGTH = 60;

export const DEFAULT_MERCHANT = 'Added by Fynx AI';

export type ToolCheck =
  | { ok: true; proposal: ActionProposal }
  | { ok: false; reason: string };

/**
 * One proposed change, validated and not yet made.
 *
 * Amounts are minor units, as integers, like everywhere else. The `tool`
 * field names the tool the model called, so the app can match it to the
 * confirmation sheet it already has for that action.
 */
export type ActionProposal =
  | {
      tool: 'add_transaction';
      amountMinor: number;
      category: string;
      isIncome: boolean;
      merchant: string;
    }
  | {
      tool: 'delete_transaction';
      transactionId: string;
      merchant: string;
      amountMinor: number;
      isIncome: boolean;
    }
  | { tool: 'add_budget'; category: string; limitMinor: number }
  | { tool: 'update_income'; monthlyIncomeMinor: number };

/**
 * Checks everything but the two things that need the database: whether a
 * category is the user's, and whether a transaction id is theirs. Those are
 * passed in already resolved, so this stays pure and every rule below is
 * tested without a database.
 *
 * A failed check is refused with a reason, never corrected. Clamping an
 * amount or substituting a default category would put a figure the user did
 * not ask for in front of them with a Confirm button under it.
 */
export function checkToolCall(input: ToolCallInput): ToolCheck {
  switch (input.name) {
    case 'add_transaction':
      return addTransaction(input);
    case 'delete_transaction':
      return deleteTransaction(input);
    case 'add_budget':
      return addBudget(input);
    case 'update_income':
      return updateIncome(input);
    default:
      return {
        ok: false,
        reason:
          "I tried to use a tool that isn't available, so I didn't change " +
          'anything.',
      };
  }
}

export interface ToolCallInput {
  name: string;
  args: Record<string, unknown>;
  /** The user's own spelling of the named category, or null if not theirs. */
  category: string | null;
  /** The named transaction, if it belongs to this user. */
  transaction: {
    id: string;
    merchant: string;
    amountMinor: number;
    isIncome: boolean;
  } | null;
  /** For the "you currently have…" wording on a category refusal. */
  categoryNames: string[];
}

function addTransaction(input: ToolCallInput): ToolCheck {
  const amountMinor = toMinor(input.args.amount);
  if (amountMinor === null) return BAD_AMOUNT;

  if (!input.category) return badCategory(input.categoryNames);

  const isIncome = input.args.isIncome;
  if (typeof isIncome !== 'boolean') {
    return {
      ok: false,
      reason:
        "I couldn't tell whether that was income or an expense, so I didn't " +
        'add it.',
    };
  }

  return {
    ok: true,
    proposal: {
      tool: 'add_transaction',
      amountMinor,
      category: input.category,
      isIncome,
      merchant: cleanMerchant(input.args.merchant),
    },
  };
}

function deleteTransaction(input: ToolCallInput): ToolCheck {
  if (typeof input.args.id !== 'string' || !input.args.id.trim()) {
    return {
      ok: false,
      reason: "I didn't get a transaction to delete, so nothing was removed.",
    };
  }

  // Resolved against this user's own rows. This is the check that stops an
  // id the model invented — or one injected through a merchant name in the
  // context — from reaching a delete the user is then asked to confirm.
  if (!input.transaction) {
    return {
      ok: false,
      reason:
        "I couldn't find that transaction in your records, so nothing was " +
        'removed.',
    };
  }

  return {
    ok: true,
    proposal: {
      tool: 'delete_transaction',
      transactionId: input.transaction.id,
      merchant: cleanMerchant(input.transaction.merchant),
      amountMinor: input.transaction.amountMinor,
      isIncome: input.transaction.isIncome,
    },
  };
}

function addBudget(input: ToolCallInput): ToolCheck {
  const limitMinor = toMinor(input.args.limit);
  if (limitMinor === null) return BAD_AMOUNT;

  if (!input.category) return badCategory(input.categoryNames);

  return {
    ok: true,
    proposal: { tool: 'add_budget', category: input.category, limitMinor },
  };
}

function updateIncome(input: ToolCallInput): ToolCheck {
  const raw = input.args.monthlyIncome;
  if (typeof raw !== 'number' || !Number.isFinite(raw)) {
    return {
      ok: false,
      reason:
        "That income figure didn't look like a number, so I left it " +
        'unchanged.',
    };
  }

  const monthlyIncomeMinor = Math.round(raw * 100);
  // Zero is allowed: it is how someone clears the figure.
  if (monthlyIncomeMinor < 0 || BigInt(monthlyIncomeMinor) > MAX_INCOME_MINOR) {
    return {
      ok: false,
      reason:
        'That income figure looked out of range, so I left it unchanged.',
    };
  }

  return { ok: true, proposal: { tool: 'update_income', monthlyIncomeMinor } };
}

const BAD_AMOUNT: ToolCheck = {
  ok: false,
  reason: "That amount didn't look right, so I didn't save anything.",
};

function badCategory(categoryNames: string[]): ToolCheck {
  return {
    ok: false,
    reason: categoryNames.length
      ? "I couldn't match that to one of your categories, so I didn't save " +
        `anything. You currently have: ${categoryNames.join(', ')}.`
      : "Your categories haven't loaded yet, so I didn't save anything.",
  };
}

/**
 * Major units to minor, positive and bounded; null when any of that fails.
 *
 * Unlike a figure the user typed, a third decimal place is rounded rather
 * than refused: the model's precision is not a signal of intent, and
 * refusing would only make it guess again.
 */
function toMinor(raw: unknown): number | null {
  if (typeof raw !== 'number' || !Number.isFinite(raw)) return null;

  const minor = Math.round(raw * 100);
  if (minor <= 0 || BigInt(minor) > MAX_AMOUNT_MINOR) return null;
  return minor;
}

/**
 * Collapses whitespace, strips control characters and caps the length.
 *
 * The line-break stripping is not cosmetic: a merchant name goes back into
 * the next turn's context block, and a newline in it could forge an extra
 * line of that block.
 *
 * Falls back to a default rather than refusing, so a transaction is never
 * turned down over a cosmetic field.
 */
function cleanMerchant(raw: unknown): string {
  if (typeof raw !== 'string') return DEFAULT_MERCHANT;

  const cleaned = raw
    // eslint-disable-next-line no-control-regex
    .replace(/[\u0000-\u001F\u007F]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  if (!cleaned) return DEFAULT_MERCHANT;
  return cleaned.length <= MAX_MERCHANT_LENGTH
    ? cleaned
    : cleaned.slice(0, MAX_MERCHANT_LENGTH).trim();
}
