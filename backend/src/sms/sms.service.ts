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

  /**
   * Saves one record, creating it or replacing the caller's own copy.
   *
   * A plain `create` used to be enough, because a forwarded message was only
   * ever written once. It is written twice now: a message captured under the
   * "ask first" mode is stored as `pendingApproval` and then stored again as
   * `parsed`, with its transaction id, when the person approves it (audit
   * M14). A second `create` on the same id would be a unique-constraint
   * error.
   *
   * Not `upsert`. Prisma's upsert selects by the primary key alone, so a
   * caller who guessed another account's record id could overwrite it. The
   * update is scoped to `{ id, userId }`, and only a row that does not exist
   * for this user is created.
   */
  async save(
    userId: string,
    dto: CreateForwardedSmsDto,
  ): Promise<ForwardedSms> {
    const data = {
      rawText: dto.rawText,
      status: dto.status,
      merchantName: dto.merchantName ?? null,
      amountMinor:
        dto.amountMinor === undefined ? null : BigInt(dto.amountMinor),
      category: dto.category ?? null,
      isIncome: dto.isIncome ?? null,
      dateTime: new Date(dto.dateTime),
      transactionId: dto.transactionId ?? null,
    };

    const updated = await this.prisma.forwardedSms.updateMany({
      where: { id: dto.id, userId },
      data,
    });
    if (updated.count > 0) {
      return this.prisma.forwardedSms.findUniqueOrThrow({
        where: { id: dto.id },
      });
    }

    return this.prisma.forwardedSms.create({
      data: { id: dto.id, userId, ...data },
    });
  }

  async remove(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.forwardedSms.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Record not found');
  }
}
