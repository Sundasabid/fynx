import { Injectable, NotFoundException } from '@nestjs/common';
import { Vault } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BOUNDED_COLLECTION_LIMIT } from '../common/pagination/page.dto';
import { CreateVaultDto, UpdateVaultDto } from './dto/vault.dto';

@Injectable()
export class VaultsService {
  constructor(private readonly prisma: PrismaService) {}

  list(userId: string): Promise<Vault[]> {
    return this.prisma.vault.findMany({
      where: { userId },
      orderBy: { createdAt: 'desc' },
      take: BOUNDED_COLLECTION_LIMIT,
    });
  }

  create(userId: string, dto: CreateVaultDto): Promise<Vault> {
    return this.prisma.vault.create({
      data: {
        id: dto.id,
        userId,
        name: dto.name.trim(),
        targetAmountMinor: BigInt(dto.targetAmountMinor),
        savedAmountMinor: BigInt(dto.savedAmountMinor ?? 0),
        colorHex: dto.colorHex,
        iconName: dto.iconName,
        createdAt: new Date(dto.createdAt),
      },
    });
  }

  async update(
    userId: string,
    id: string,
    dto: UpdateVaultDto,
  ): Promise<Vault> {
    await this.assertOwned(userId, id);

    return this.prisma.vault.update({
      where: { id },
      data: {
        ...(dto.name !== undefined && { name: dto.name.trim() }),
        ...(dto.targetAmountMinor !== undefined && {
          targetAmountMinor: BigInt(dto.targetAmountMinor),
        }),
        ...(dto.savedAmountMinor !== undefined && {
          savedAmountMinor: BigInt(dto.savedAmountMinor),
        }),
        ...(dto.colorHex !== undefined && { colorHex: dto.colorHex }),
        ...(dto.iconName !== undefined && { iconName: dto.iconName }),
      },
    });
  }

  async remove(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.vault.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Vault not found');
  }

  private async assertOwned(userId: string, id: string): Promise<void> {
    const existing = await this.prisma.vault.findFirst({
      where: { id, userId },
      select: { id: true },
    });
    if (!existing) throw new NotFoundException('Vault not found');
  }
}
