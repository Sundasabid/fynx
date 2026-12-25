import { Injectable, NotFoundException } from '@nestjs/common';
import { Budget } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BOUNDED_COLLECTION_LIMIT } from '../common/pagination/page.dto';
import { SaveBudgetDto, UpdateSpentDto } from './dto/budget.dto';

@Injectable()
export class BudgetsService {
  constructor(private readonly prisma: PrismaService) {}

  /** Not paginated; every screen listing budgets also totals them. */
  list(userId: string): Promise<Budget[]> {
    return this.prisma.budget.findMany({
      where: { userId },
      orderBy: { category: 'asc' },
      take: BOUNDED_COLLECTION_LIMIT,
    });
  }

  /**
   * Upsert by id.
   *
   * `spentMinor` is deliberately not in the DTO and not written here: it
   * belongs to the ledger, and moving it outside a transaction write is how
   * a budget starts disagreeing with the transactions behind it (audit C5).
   */
  async save(userId: string, dto: SaveBudgetDto): Promise<Budget> {
    const fields = {
      category: dto.category,
      limitMinor: BigInt(dto.limitMinor),
      period: dto.period,
    };

    // The id is the primary key, so an upsert keyed on it alone would let a
    // caller overwrite someone else's budget by guessing their id. Checking
    // ownership first is what scopes the write to this user.
    const existing = await this.prisma.budget.findUnique({
      where: { id: dto.id },
      select: { userId: true },
    });

    if (existing && existing.userId !== userId) {
      throw new NotFoundException('Budget not found');
    }

    return existing
      ? this.prisma.budget.update({ where: { id: dto.id }, data: fields })
      : this.prisma.budget.create({ data: { id: dto.id, userId, ...fields } });
  }

  /**
   * Recomputes `spentMinor` from the ledger itself.
   *
   * This is what `updateSpentAmount` should mean now that there is a database
   * able to answer it: rather than trusting a figure from the client, add up
   * the transactions in the category and store that.
   */
  async recomputeSpent(userId: string, category: string): Promise<Budget[]> {
    const spent = await this.prisma.transaction.aggregate({
      where: { userId, category, isIncome: false },
      _sum: { amountMinor: true },
    });

    await this.prisma.budget.updateMany({
      where: { userId, category },
      data: { spentMinor: spent._sum.amountMinor ?? 0n },
    });

    return this.prisma.budget.findMany({ where: { userId, category } });
  }

  /** Sets an explicit figure, for a correction the ledger cannot justify. */
  async setSpent(
    userId: string,
    category: string,
    dto: UpdateSpentDto,
  ): Promise<Budget[]> {
    const updated = await this.prisma.budget.updateMany({
      where: { userId, category },
      data: { spentMinor: BigInt(dto.spentMinor) },
    });

    if (updated.count === 0) {
      throw new NotFoundException('No budget for that category');
    }

    return this.prisma.budget.findMany({ where: { userId, category } });
  }

  async remove(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.budget.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Budget not found');
  }
}
