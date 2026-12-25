import {
  ConflictException,
  Injectable,
  NotFoundException,
  UnprocessableEntityException,
} from '@nestjs/common';
import { Prisma, Transaction } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { buildPage, decodeCursor } from '../common/pagination/cursor';
import { PageResult, resolveLimit } from '../common/pagination/page.dto';
import {
  CreateTransactionDto,
  TransactionPageQueryDto,
  TransactionRangeQueryDto,
  TotalsQueryDto,
} from './dto/transaction.dto';

/** What `getTotalsBetween` answers with. */
export interface TransactionTotals {
  incomeMinor: bigint;
  expenseMinor: bigint;
  byCategoryMinor: Record<string, bigint>;
  count: number;
}

@Injectable()
export class TransactionsService {
  constructor(private readonly prisma: PrismaService) {}

  // --------------------------------------------------------- the page ---

  /**
   * One page of transactions, newest first, with the whole filter applied in
   * SQL.
   *
   * Filtering in the query rather than after fetching is the point of this
   * endpoint. Firestore cannot filter and order on different fields without
   * a composite index, so the app currently filters each page it has already
   * fetched — which means a page can come back short while rows still match,
   * and the list looks finished when it is not (audit H6).
   */
  async page(
    userId: string,
    query: TransactionPageQueryDto,
  ): Promise<PageResult<Transaction>> {
    const limit = resolveLimit(query.limit);
    const cursor = decodeCursor(query.cursor);

    const rows = await this.prisma.transaction.findMany({
      where: {
        userId,
        ...this.filterWhere(query),
        ...(cursor && {
          // Keyset: everything strictly after the last row in the sort order
          // (dateTime desc, id desc). Expressed as "older date, or same date
          // with a smaller id" so rows sharing a timestamp are not skipped.
          OR: [
            { dateTime: { lt: new Date(cursor.key) } },
            {
              dateTime: new Date(cursor.key),
              id: { lt: cursor.id },
            },
          ],
        }),
      },
      orderBy: [{ dateTime: 'desc' }, { id: 'desc' }],
      // One more than asked for, so `nextCursor` can be null exactly on the
      // last page without counting the table.
      take: limit + 1,
    });

    return buildPage(rows, limit, (row) => ({
      key: row.dateTime.toISOString(),
      id: row.id,
    }));
  }

  private filterWhere(
    query: TransactionPageQueryDto,
  ): Prisma.TransactionWhereInput {
    const search = query.search?.trim();

    return {
      ...(query.category && { category: query.category }),
      ...(query.source && { source: query.source }),
      ...((query.from || query.to) && {
        dateTime: {
          ...(query.from && { gte: new Date(query.from) }),
          ...(query.to && { lte: new Date(query.to) }),
        },
      }),
      ...(search && {
        // The same three fields `TransactionFilter.matches` searches, so the
        // app and the API agree on what "search" means.
        OR: [
          { merchant: { contains: search, mode: 'insensitive' } },
          { category: { contains: search, mode: 'insensitive' } },
          { paymentMethod: { contains: search, mode: 'insensitive' } },
        ],
      }),
    };
  }

  // ------------------------------------------------------- the windows ---

  /**
   * One date window, newest first — what the dashboard, insights, analytics,
   * the co-pilot and the credit score read. Not paginated, but always
   * capped.
   */
  between(
    userId: string,
    query: TransactionRangeQueryDto,
  ): Promise<Transaction[]> {
    return this.prisma.transaction.findMany({
      where: {
        userId,
        dateTime: { gte: new Date(query.from), lte: new Date(query.to) },
        ...(query.isIncome !== undefined && { isIncome: query.isIncome }),
      },
      orderBy: [{ dateTime: 'desc' }, { id: 'desc' }],
      take: query.limit ?? 500,
    });
  }

  recent(userId: string, limit = 20): Promise<Transaction[]> {
    return this.prisma.transaction.findMany({
      where: { userId },
      orderBy: [{ dateTime: 'desc' }, { id: 'desc' }],
      take: limit,
    });
  }

  /**
   * Totals for a window, without handing back the rows.
   *
   * Two grouped queries instead of thousands of entities in app memory. This
   * is the aggregate Firestore has no answer for — it has no GROUP BY, so
   * the app had to read the window and add it up itself.
   */
  async totals(
    userId: string,
    query: TotalsQueryDto,
  ): Promise<TransactionTotals> {
    const window = {
      userId,
      dateTime: { gte: new Date(query.from), lte: new Date(query.to) },
    };

    const [byIncome, byCategory] = await Promise.all([
      this.prisma.transaction.groupBy({
        by: ['isIncome'],
        where: window,
        _sum: { amountMinor: true },
        _count: { _all: true },
      }),
      this.prisma.transaction.groupBy({
        by: ['category'],
        where: { ...window, isIncome: false },
        _sum: { amountMinor: true },
      }),
    ]);

    const income =
      byIncome.find((row) => row.isIncome)?._sum.amountMinor ?? 0n;
    const expense =
      byIncome.find((row) => !row.isIncome)?._sum.amountMinor ?? 0n;
    const count = byIncome.reduce((sum, row) => sum + row._count._all, 0);

    return {
      incomeMinor: income,
      expenseMinor: expense,
      // Expenses only; income is not a category breakdown.
      byCategoryMinor: Object.fromEntries(
        byCategory.map((row) => [row.category, row._sum.amountMinor ?? 0n]),
      ),
      count,
    };
  }

  // -------------------------------------------------------- the writes ---

  /**
   * Adds a transaction and moves its category budget's `spentMinor`, in one
   * database transaction (audit C5).
   *
   * Both writes land or neither does. A half-applied save leaves the budget
   * disagreeing with the ledger, and nothing reconciles the two afterwards —
   * the app has a test pinning this behaviour for the Firestore version and
   * the same guarantee has to hold here.
   */
  async create(
    userId: string,
    dto: CreateTransactionDto,
  ): Promise<Transaction> {
    await this.assertCategoryBelongsToUser(userId, dto.category);

    // Derived here, never taken from the request: a client that could set
    // its own budget impact could spend without the budget noticing.
    const impact = dto.isIncome ? 0n : BigInt(dto.amountMinor);

    try {
      return await this.prisma.$transaction(async (tx) => {
        const created = await tx.transaction.create({
          data: {
            id: dto.id,
            userId,
            merchant: dto.merchant.trim(),
            category: dto.category,
            amountMinor: BigInt(dto.amountMinor),
            dateTime: new Date(dto.dateTime),
            paymentMethod: dto.paymentMethod,
            source: dto.source,
            isIncome: dto.isIncome,
            receiptId: dto.receiptId ?? null,
            smsRecordId: dto.smsRecordId ?? null,
            voiceRecordId: dto.voiceRecordId ?? null,
          },
        });

        if (impact !== 0n) {
          // No matching budget is a no-op, not an error: a user may well
          // spend in a category they have not budgeted.
          await tx.budget.updateMany({
            where: { userId, category: dto.category },
            data: { spentMinor: { increment: impact } },
          });
        }

        return created;
      });
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        // The client supplied this id, so a clash means the request already
        // succeeded once — a retry after a dropped response, most likely.
        throw new ConflictException('That transaction already exists');
      }
      throw error;
    }
  }

  /**
   * Deletes a transaction and gives its impact back to the budget, in the
   * same single atomic write.
   *
   * The category and the amount are read from the stored row rather than
   * taken from the caller. The app's interface still passes them, because
   * its callers hold a receipt or an SMS record rather than the transaction,
   * but the server knows them and a client is not what should be
   * authoritative about how much to refund.
   */
  async remove(userId: string, id: string): Promise<void> {
    await this.prisma.$transaction(async (tx) => {
      const existing = await tx.transaction.findFirst({
        where: { id, userId },
        select: { id: true, category: true, amountMinor: true, isIncome: true },
      });

      if (!existing) throw new NotFoundException('Transaction not found');

      await tx.transaction.delete({ where: { id: existing.id } });

      const refund = existing.isIncome ? 0n : existing.amountMinor;
      if (refund !== 0n) {
        await tx.budget.updateMany({
          where: { userId, category: existing.category },
          data: { spentMinor: { decrement: refund } },
        });
      }
    });
  }

  /**
   * A transaction may only use a category the user actually has.
   *
   * Checked for every write, not just the manual ones: the AI paths are
   * exactly where an invented category would otherwise get in (audit H4).
   */
  private async assertCategoryBelongsToUser(
    userId: string,
    category: string,
  ): Promise<void> {
    const found = await this.prisma.category.findFirst({
      where: { userId, name: { equals: category, mode: 'insensitive' } },
      select: { id: true },
    });

    if (!found) {
      throw new UnprocessableEntityException({
        message: 'Unknown category',
        errors: { category: ['That category does not exist.'] },
      });
    }
  }
}
