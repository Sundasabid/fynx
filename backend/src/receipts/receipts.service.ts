import { Injectable, NotFoundException } from '@nestjs/common';
import { Receipt } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { buildPage, decodeCursor } from '../common/pagination/cursor';
import { PageQueryDto, PageResult, resolveLimit } from '../common/pagination/page.dto';
import { CreateReceiptDto } from './dto/receipt.dto';

/** The gallery's header figures, which the app could not compute before. */
export interface ReceiptTotals {
  count: number;
  totalMinor: bigint;
}

@Injectable()
export class ReceiptsService {
  constructor(private readonly prisma: PrismaService) {}

  async page(
    userId: string,
    query: PageQueryDto,
  ): Promise<PageResult<Receipt>> {
    const limit = resolveLimit(query.limit);
    const cursor = decodeCursor(query.cursor);

    const rows = await this.prisma.receipt.findMany({
      where: {
        userId,
        ...(cursor && {
          OR: [
            { dateTime: { lt: new Date(cursor.key) } },
            { dateTime: new Date(cursor.key), id: { lt: cursor.id } },
          ],
        }),
      },
      orderBy: [{ dateTime: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });

    return buildPage(rows, limit, (row) => ({
      key: row.dateTime.toISOString(),
      id: row.id,
    }));
  }

  async byId(userId: string, id: string): Promise<Receipt> {
    const receipt = await this.prisma.receipt.findFirst({
      where: { id, userId },
    });
    if (!receipt) throw new NotFoundException('Receipt not found');
    return receipt;
  }

  /**
   * Lifetime count and sum.
   *
   * One aggregate query instead of reading every receipt to add them up,
   * which is what the gallery had to do before and why it could only show a
   * total for the rows it happened to have loaded.
   */
  async totals(userId: string): Promise<ReceiptTotals> {
    const result = await this.prisma.receipt.aggregate({
      where: { userId },
      _count: { _all: true },
      _sum: { amountMinor: true },
    });

    return {
      count: result._count._all,
      totalMinor: result._sum.amountMinor ?? 0n,
    };
  }

  create(userId: string, dto: CreateReceiptDto): Promise<Receipt> {
    return this.prisma.receipt.create({
      data: {
        id: dto.id,
        userId,
        imagePath: dto.imagePath,
        merchantName: dto.merchantName.trim(),
        amountMinor: BigInt(dto.amountMinor),
        category: dto.category,
        dateTime: new Date(dto.dateTime),
      },
    });
  }

  async remove(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.receipt.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Receipt not found');
    // TODO(storage): delete the uploaded image too, once the upload
    // endpoint has a storage backend behind it.
  }
}
