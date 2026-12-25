import { Injectable, NotFoundException } from '@nestjs/common';
import { Subscription } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BOUNDED_COLLECTION_LIMIT } from '../common/pagination/page.dto';
import {
  CreateSubscriptionDto,
  UpdateSubscriptionDto,
} from './dto/subscription.dto';

@Injectable()
export class SubscriptionsService {
  constructor(private readonly prisma: PrismaService) {}

  /** Soonest due first: the radar screen is about what is coming up. */
  list(userId: string): Promise<Subscription[]> {
    return this.prisma.subscription.findMany({
      where: { userId },
      orderBy: { nextDueDate: 'asc' },
      take: BOUNDED_COLLECTION_LIMIT,
    });
  }

  create(
    userId: string,
    dto: CreateSubscriptionDto,
  ): Promise<Subscription> {
    return this.prisma.subscription.create({
      data: {
        id: dto.id,
        userId,
        name: dto.name.trim(),
        amountMinor: BigInt(dto.amountMinor),
        nextDueDate: new Date(dto.nextDueDate),
        cycle: dto.cycle,
        category: dto.category,
      },
    });
  }

  async update(
    userId: string,
    id: string,
    dto: UpdateSubscriptionDto,
  ): Promise<Subscription> {
    await this.assertOwned(userId, id);

    return this.prisma.subscription.update({
      where: { id },
      data: {
        ...(dto.name !== undefined && { name: dto.name.trim() }),
        ...(dto.amountMinor !== undefined && {
          amountMinor: BigInt(dto.amountMinor),
        }),
        ...(dto.nextDueDate !== undefined && {
          nextDueDate: new Date(dto.nextDueDate),
        }),
        ...(dto.cycle !== undefined && { cycle: dto.cycle }),
        ...(dto.category !== undefined && { category: dto.category }),
      },
    });
  }

  async remove(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.subscription.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) {
      throw new NotFoundException('Subscription not found');
    }
  }

  private async assertOwned(userId: string, id: string): Promise<void> {
    const existing = await this.prisma.subscription.findFirst({
      where: { id, userId },
      select: { id: true },
    });
    if (!existing) throw new NotFoundException('Subscription not found');
  }
}
