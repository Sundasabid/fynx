import { Injectable, NotFoundException } from '@nestjs/common';
import { Challenge, PlannedPurchase } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BOUNDED_COLLECTION_LIMIT } from '../common/pagination/page.dto';
import {
  SaveChallengeDto,
  SavePlannedPurchaseDto,
} from './dto/copilot.dto';

@Injectable()
export class CopilotService {
  constructor(private readonly prisma: PrismaService) {}

  // ----------------------------------------------- planned purchases ---

  listPurchases(userId: string): Promise<PlannedPurchase[]> {
    return this.prisma.plannedPurchase.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
      take: BOUNDED_COLLECTION_LIMIT,
    });
  }

  async savePurchase(
    userId: string,
    dto: SavePlannedPurchaseDto,
  ): Promise<PlannedPurchase> {
    const fields = {
      name: dto.name.trim(),
      amountMinor: BigInt(dto.amountMinor),
      targetDate: new Date(dto.targetDate),
      createdAt: new Date(dto.createdAt),
      aiAdvice: dto.aiAdvice ?? null,
    };

    const existing = await this.prisma.plannedPurchase.findUnique({
      where: { id: dto.id },
      select: { userId: true },
    });
    if (existing && existing.userId !== userId) {
      throw new NotFoundException('Purchase not found');
    }

    return existing
      ? this.prisma.plannedPurchase.update({
          where: { id: dto.id },
          data: fields,
        })
      : this.prisma.plannedPurchase.create({
          data: { id: dto.id, userId, ...fields },
        });
  }

  async removePurchase(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.plannedPurchase.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Purchase not found');
  }

  // ------------------------------------------------------- challenges ---

  listChallenges(userId: string): Promise<Challenge[]> {
    return this.prisma.challenge.findMany({
      where: { userId },
      orderBy: { weekStart: 'desc' },
      take: BOUNDED_COLLECTION_LIMIT,
    });
  }

  /**
   * Creates or edits a challenge's text.
   *
   * Never its state: `isAccepted` and `isCompleted` change only through
   * `POST /me/onyx-points`, which performs the transition and the award in
   * one database transaction. A client able to set them here could grant
   * itself the points that follow (audit H9).
   */
  async saveChallenge(
    userId: string,
    dto: SaveChallengeDto,
  ): Promise<Challenge> {
    const fields = {
      title: dto.title.trim(),
      description: dto.description.trim(),
      weekStart: new Date(dto.weekStart),
      savingsAmountMinor:
        dto.savingsAmountMinor === undefined
          ? null
          : BigInt(dto.savingsAmountMinor),
    };

    const existing = await this.prisma.challenge.findUnique({
      where: { id: dto.id },
      select: { userId: true },
    });
    if (existing && existing.userId !== userId) {
      throw new NotFoundException('Challenge not found');
    }

    return existing
      ? this.prisma.challenge.update({ where: { id: dto.id }, data: fields })
      : this.prisma.challenge.create({
          data: { id: dto.id, userId, ...fields },
        });
  }

  async removeChallenge(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.challenge.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Challenge not found');
  }
}
