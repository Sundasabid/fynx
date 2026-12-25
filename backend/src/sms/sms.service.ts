import { Injectable, NotFoundException } from '@nestjs/common';
import { ForwardedSms } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { buildPage, decodeCursor } from '../common/pagination/cursor';
import {
  PageQueryDto,
  PageResult,
  resolveLimit,
} from '../common/pagination/page.dto';
import { CreateForwardedSmsDto } from './dto/sms.dto';

@Injectable()
export class SmsService {
  constructor(private readonly prisma: PrismaService) {}

  async page(
    userId: string,
    query: PageQueryDto,
  ): Promise<PageResult<ForwardedSms>> {
    const limit = resolveLimit(query.limit);
    const cursor = decodeCursor(query.cursor);

    const rows = await this.prisma.forwardedSms.findMany({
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

  create(
    userId: string,
    dto: CreateForwardedSmsDto,
  ): Promise<ForwardedSms> {
    return this.prisma.forwardedSms.create({
      data: {
        id: dto.id,
        userId,
        rawText: dto.rawText,
        status: dto.status,
        merchantName: dto.merchantName ?? null,
        amountMinor:
          dto.amountMinor === undefined ? null : BigInt(dto.amountMinor),
        category: dto.category ?? null,
        isIncome: dto.isIncome ?? null,
        dateTime: new Date(dto.dateTime),
        transactionId: dto.transactionId ?? null,
      },
    });
  }

  async remove(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.forwardedSms.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Record not found');
  }
}
