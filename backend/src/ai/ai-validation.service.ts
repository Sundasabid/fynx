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
    problems.push(...checkAmountMinor(amountMinor));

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
    const dateCheck = checkDate(extracted.dateTime);
    problems.push(...dateCheck.problems);
    const dateTime = dateCheck.date;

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

  /**
   * Validates a voice note, which is checked less strictly than a receipt.
   *
   * The two differ on purpose. A receipt or an SMS is read and the result is
   * offered as a finished transaction, so a missing merchant or a category
   * the user does not have is a reason to refuse the whole thing. A voice
   * note always goes to the review screen first, where the person sees every
   * field, picks the category from their own list and corrects the rest
   * before anything is written.
   *
   * So the amount is still strict — it is the one figure a person would
   * accept without re-reading, and inventing it is exactly what audit H4 is
   * about — while the merchant, category, payment method and date come back
   * as guesses that may be null. A guess the user must look at anyway is not
   * worth throwing away a paid transcription for.
   */
  async checkVoiceNote(
    userId: string,
    heard: HeardVoiceNote,
  ): Promise<VoiceOutcome> {
    const problems = checkAmountMinor(heard.amountMinor);
    if (problems.length > 0) return { ok: false, problems };

    // A date is optional here: most people say "I spent 500 on lunch" with no
    // date at all, and the review screen defaults to today. A date that *was*
    // said but makes no sense is dropped rather than refused, for the same
    // reason — the field is visible and editable.
    const dateCheck = checkDate(heard.dateTime);

    return {
      ok: true,
      record: {
        transcript:
          typeof heard.transcript === 'string'
            ? heard.transcript.trim().slice(0, 2000)
            : '',
        amountMinor: heard.amountMinor as number,
        merchant: trimmedOrNull(heard.merchant, 200),
        category: await this.matchCategory(userId, heard.category),
        paymentMethod: trimmedOrNull(heard.paymentMethod, 80),
        dateTime: dateCheck.date,
        isIncome: heard.isIncome === true,
        notes: trimmedOrNull(heard.notes, 500),
        confidence:
          typeof heard.confidence === 'number' &&
          Number.isFinite(heard.confidence)
            ? Math.min(Math.max(heard.confidence, 0), 1)
            : 0,
      },
    };
  }

  /**
   * Returns the user's own spelling of a category, or null when the model
   * named one they do not have.
   *
   * Never creates a category: writing a transaction into a name the user has
   * never seen is how a model would otherwise add one.
   */
  private async matchCategory(
    userId: string,
    raw: unknown,
  ): Promise<string | null> {
    if (typeof raw !== 'string' || !raw.trim()) return null;

    const match = await this.prisma.category.findFirst({
      where: { userId, name: { equals: raw.trim(), mode: 'insensitive' } },
      select: { name: true },
    });

    return match?.name ?? null;
  }
}

/**
 * The amount rule, shared by both paths.
 *
 * `unknown` on purpose: a model's answer is a claim until it has been
 * checked, and `typeof` is the only thing that settles it.
 */
function checkAmountMinor(amountMinor: unknown): string[] {
  if (
    typeof amountMinor !== 'number' ||
    !Number.isFinite(amountMinor) ||
    !Number.isInteger(amountMinor)
  ) {
    // Covers NaN and Infinity, which is how a model's "N/A" arrives after a
    // JSON round trip.
    return ['The amount could not be read.'];
  }
  if (amountMinor <= 0) return ['The amount has to be more than zero.'];
  if (BigInt(amountMinor) > MAX_AMOUNT_MINOR) {
    return ['That amount is too large to be right.'];
  }
  return [];
}

/** The date rule, shared by both paths. */
function checkDate(raw: unknown): { date: Date | null; problems: string[] } {
  const parsed =
    typeof raw === 'string' || typeof raw === 'number' ? new Date(raw) : null;

  if (!parsed || Number.isNaN(parsed.getTime())) {
    return { date: null, problems: ['The date could not be read.'] };
  }
  if (parsed < AiValidationService.EARLIEST_DATE) {
    return { date: null, problems: ['That date is too far in the past.'] };
  }
  if (
    parsed.getTime() >
    Date.now() + AiValidationService.FUTURE_TOLERANCE_MS
  ) {
    return { date: null, problems: ['That date is in the future.'] };
  }
  return { date: parsed, problems: [] };
}

function trimmedOrNull(value: unknown, maxLength: number): string | null {
  return typeof value === 'string' && value.trim()
    ? value.trim().slice(0, maxLength)
    : null;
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

/** What a model claims it heard in a voice note. */
export interface HeardVoiceNote {
  transcript?: unknown;
  amountMinor?: unknown;
  merchant?: unknown;
  category?: unknown;
  paymentMethod?: unknown;
  dateTime?: unknown;
  isIncome?: unknown;
  notes?: unknown;
  confidence?: unknown;
}

/**
 * A voice note the review screen can show.
 *
 * Only the amount is guaranteed. Everything else is what was made out, and
 * null means "say nothing about this" rather than "empty" — the screen leaves
 * such a field blank instead of filling it with a guess.
 */
export interface HeardRecord {
  transcript: string;
  amountMinor: number;
  merchant: string | null;
  category: string | null;
  paymentMethod: string | null;
  dateTime: Date | null;
  isIncome: boolean;
  notes: string | null;
  confidence: number;
}

export type VoiceOutcome =
  | { ok: true; record: HeardRecord }
  | { ok: false; problems: string[] };
