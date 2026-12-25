import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { MAX_AMOUNT_MINOR } from '../common/money';

/**
 * Checks what a model claims to have extracted, before any of it is offered
 * to the user as a transaction.
 *
 * This is audit H4. The app validates chat *tool calls* already
 * (`lib/domain/usecases/chat/validate_ai_action.dart`), but the receipt and
 * SMS extraction paths pass `jsonDecode`'s output straight through — so a bad
 * parse becomes a transaction with whatever amount and category the model
 * invented. The same checks belong on all three paths, and on the server,
 * where a client cannot skip them.
 *
 * A failed check is a rejection, never a correction: silently clamping an
 * amount or swapping in a default category would put a wrong figure in the
 * user's ledger while looking like it worked.
 */
@Injectable()
export class AiValidationService {
  /** Nothing older than this is plausible as a receipt or an SMS. */
  static readonly EARLIEST_DATE = new Date('2015-01-01T00:00:00.000Z');

  /** A little slack for clock skew, but not a date in next year. */
  static readonly FUTURE_TOLERANCE_MS = 36 * 60 * 60 * 1000;

  constructor(private readonly prisma: PrismaService) {}

  /**
   * Validates one extracted record against this user's own data.
   *
   * Returns the cleaned values, or the reasons it was refused. The caller
   * reports the reasons rather than throwing, because "this receipt could not
   * be read" is a normal outcome the user should see, not a server error.
   */
  async checkExtraction(
    userId: string,
    extracted: ExtractedRecord,
  ): Promise<ValidationOutcome> {
    const problems: string[] = [];

    // --- amount ---
    const amountMinor = extracted.amountMinor;
    if (
      typeof amountMinor !== 'number' ||
      !Number.isFinite(amountMinor) ||
      !Number.isInteger(amountMinor)
    ) {
      // Covers NaN and Infinity, which is how a model's "N/A" arrives after
      // a JSON round trip.
      problems.push('The amount could not be read.');
    } else if (amountMinor <= 0) {
      problems.push('The amount has to be more than zero.');
    } else if (BigInt(amountMinor) > MAX_AMOUNT_MINOR) {
      problems.push('That amount is too large to be right.');
    }

    // --- category ---
    let category: string | null = null;
    if (typeof extracted.category !== 'string' || !extracted.category.trim()) {
      problems.push('No category was identified.');
    } else {
      // Must be one of *this user's* categories: a model inventing
      // "Groceries & Household" would otherwise create a category by writing
      // a transaction into it.
      const match = await this.prisma.category.findFirst({
        where: {
          userId,
          name: { equals: extracted.category.trim(), mode: 'insensitive' },
        },
        select: { name: true },
      });

      if (!match) {
        problems.push('That category is not one of yours.');
      } else {
        // The user's own spelling wins, not the model's.
        category = match.name;
      }
    }

    // --- date ---
    let dateTime: Date | null = null;
    // `unknown` on purpose: this is a model's answer, so the type is a claim
    // until it has been checked. Anything but a string or a number is not a
    // date, whatever it looks like.
    const raw = extracted.dateTime;
    const parsed =
      typeof raw === 'string' || typeof raw === 'number'
        ? new Date(raw)
        : null;
    if (!parsed || Number.isNaN(parsed.getTime())) {
      problems.push('The date could not be read.');
    } else if (parsed < AiValidationService.EARLIEST_DATE) {
      problems.push('That date is too far in the past.');
    } else if (
      parsed.getTime() >
      Date.now() + AiValidationService.FUTURE_TOLERANCE_MS
    ) {
      problems.push('That date is in the future.');
    } else {
      dateTime = parsed;
    }

    // --- merchant ---
    const merchant =
      typeof extracted.merchant === 'string' && extracted.merchant.trim()
        ? extracted.merchant.trim().slice(0, 200)
        : null;
    if (!merchant) problems.push('No merchant was identified.');

    if (problems.length > 0) {
      return { ok: false, problems };
    }

    return {
      ok: true,
      record: {
        merchant: merchant as string,
        category: category as string,
        amountMinor: amountMinor as number,
        dateTime: dateTime as Date,
        isIncome: extracted.isIncome === true,
      },
    };
  }
}

/** What a model handed back, before anything is believed about it. */
export interface ExtractedRecord {
  merchant?: unknown;
  category?: unknown;
  amountMinor?: unknown;
  dateTime?: unknown;
  isIncome?: unknown;
}

/** What survived the checks. */
export interface CleanRecord {
  merchant: string;
  category: string;
  amountMinor: number;
  dateTime: Date;
  isIncome: boolean;
}

export type ValidationOutcome =
  | { ok: true; record: CleanRecord }
  | { ok: false; problems: string[] };
