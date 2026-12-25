import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Category } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service';
import { BOUNDED_COLLECTION_LIMIT } from '../common/pagination/page.dto';
import { DEFAULT_CATEGORIES } from './default-categories';
import {
  CreateCategoryDto,
  UpdateCategoryDto,
} from './dto/category.dto';

@Injectable()
export class CategoriesService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Every category, expenses first then income, alphabetical within each.
   *
   * Not paginated: a person has a handful and every screen that lists them
   * also uses the whole set to label transactions. Capped all the same, so
   * it can never become an unbounded read (audit C1).
   */
  list(userId: string): Promise<Category[]> {
    return this.prisma.category.findMany({
      where: { userId },
      orderBy: [{ type: 'asc' }, { name: 'asc' }],
      take: BOUNDED_COLLECTION_LIMIT,
    });
  }

  async create(userId: string, dto: CreateCategoryDto): Promise<Category> {
    await this.assertNameIsFree(userId, dto.type, dto.name);

    return this.prisma.category.create({
      data: {
        id: dto.id,
        userId,
        name: dto.name.trim(),
        iconCodePoint: dto.iconCodePoint,
        colorHex: dto.colorHex,
        type: dto.type,
        isDefault: false,
      },
    });
  }

  async update(
    userId: string,
    id: string,
    dto: UpdateCategoryDto,
  ): Promise<Category> {
    const existing = await this.prisma.category.findFirst({
      where: { id, userId },
    });
    if (!existing) throw new NotFoundException('Category not found');

    if (dto.name && dto.name.trim() !== existing.name) {
      await this.assertNameIsFree(userId, existing.type, dto.name, id);
    }

    return this.prisma.category.update({
      where: { id },
      data: {
        ...(dto.name !== undefined && { name: dto.name.trim() }),
        ...(dto.iconCodePoint !== undefined && {
          iconCodePoint: dto.iconCodePoint,
        }),
        ...(dto.colorHex !== undefined && { colorHex: dto.colorHex }),
      },
    });
  }

  /**
   * Deletes a category the user added.
   *
   * A default is refused rather than deleted: the app's category pickers
   * assume the defaults exist, and `resetToDefaults` is the way back to a
   * known set.
   */
  async remove(userId: string, id: string): Promise<void> {
    const existing = await this.prisma.category.findFirst({
      where: { id, userId },
      select: { id: true, isDefault: true },
    });
    if (!existing) throw new NotFoundException('Category not found');

    if (existing.isDefault) {
      throw new ForbiddenException('A default category cannot be deleted');
    }

    await this.prisma.category.delete({ where: { id } });
  }

  /**
   * Restores the starting set.
   *
   * Only the defaults are touched — a category the user made is theirs, and
   * "reset to defaults" is not a request to delete their own work. Existing
   * transactions keep their category *name*, so nothing in the ledger is
   * orphaned by this.
   */
  async resetToDefaults(userId: string): Promise<Category[]> {
    await this.prisma.$transaction(async (tx) => {
      await tx.category.deleteMany({ where: { userId, isDefault: true } });
      await tx.category.createMany({
        data: DEFAULT_CATEGORIES.map((category) => ({
          id: randomUUID(),
          userId,
          name: category.name,
          iconCodePoint: category.iconCodePoint,
          colorHex: category.colorHex,
          type: category.type,
          isDefault: true,
        })),
      });
    });

    return this.list(userId);
  }

  /**
   * Case-insensitive uniqueness per user and type.
   *
   * The database's unique index is case-sensitive, so "Food" and "food" would
   * both get in and the app would show two categories that look identical.
   * The migration adds a functional index for this; the check here is what
   * turns the clash into a readable 409 instead of a constraint error.
   */
  private async assertNameIsFree(
    userId: string,
    type: Category['type'],
    name: string,
    exceptId?: string,
  ): Promise<void> {
    const clash = await this.prisma.category.findFirst({
      where: {
        userId,
        type,
        name: { equals: name.trim(), mode: 'insensitive' },
        ...(exceptId && { id: { not: exceptId } }),
      },
      select: { id: true },
    });

    if (clash) {
      throw new ConflictException({
        message: 'That category already exists',
        errors: { name: ['You already have a category with that name.'] },
      });
    }
  }
}
