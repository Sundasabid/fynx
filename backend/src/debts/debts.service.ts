import { Injectable, NotFoundException } from '@nestjs/common';
import { Debt } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BOUNDED_COLLECTION_LIMIT } from '../common/pagination/page.dto';
import { CreateDebtDto, UpdateDebtDto } from './dto/debt.dto';

@Injectable()
export class DebtsService {
  constructor(private readonly prisma: PrismaService) {}

  list(userId: string): Promise<Debt[]> {
    return this.prisma.debt.findMany({
      where: { userId },
      orderBy: { dateTime: 'desc' },
      take: BOUNDED_COLLECTION_LIMIT,
    });
  }

  create(userId: string, dto: CreateDebtDto): Promise<Debt> {
    return this.prisma.debt.create({
      data: {
        id: dto.id,
        userId,
        personName: dto.personName.trim(),
        phoneNumber: dto.phoneNumber ?? null,
        amountMinor: BigInt(dto.amountMinor),
        dateTime: new Date(dto.dateTime),
        type: dto.type,
        isSettled: dto.isSettled ?? false,
      },
    });
  }

  async update(userId: string, id: string, dto: UpdateDebtDto): Promise<Debt> {
    await this.assertOwned(userId, id);

    return this.prisma.debt.update({
      where: { id },
      data: {
        ...(dto.personName !== undefined && {
          personName: dto.personName.trim(),
        }),
        ...(dto.phoneNumber !== undefined && { phoneNumber: dto.phoneNumber }),
        ...(dto.amountMinor !== undefined && {
          amountMinor: BigInt(dto.amountMinor),
        }),
        ...(dto.dateTime !== undefined && {
          dateTime: new Date(dto.dateTime),
        }),
        ...(dto.isSettled !== undefined && { isSettled: dto.isSettled }),
      },
    });
  }

  async remove(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.debt.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Debt not found');
  }

  private async assertOwned(userId: string, id: string): Promise<void> {
    const existing = await this.prisma.debt.findFirst({
      where: { id, userId },
      select: { id: true },
    });
    if (!existing) throw new NotFoundException('Debt not found');
  }
}
