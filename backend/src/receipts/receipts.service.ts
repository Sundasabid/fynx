import {
  BadRequestException,
  HttpException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Receipt } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { buildPage, decodeCursor } from '../common/pagination/cursor';
import { PageQueryDto, PageResult, resolveLimit } from '../common/pagination/page.dto';
import { CreateReceiptDto } from './dto/receipt.dto';
import { checkReceiptImage } from './receipt-images';
import {
  imageReference,
  parseImageReference,
  ReceiptStorageService,
  StoredImageBytes,
} from './receipt-storage.service';

/** The gallery's header figures, which the app could not compute before. */
export interface ReceiptTotals {
  count: number;
  totalMinor: bigint;
}

@Injectable()
export class ReceiptsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly storage: ReceiptStorageService,
  ) {}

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
    // Read the path before the row goes, so the file can be found afterwards.
    const receipt = await this.prisma.receipt.findFirst({
      where: { id, userId },
      select: { imagePath: true },
    });
    if (!receipt) throw new NotFoundException('Receipt not found');

    const deleted = await this.prisma.receipt.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Receipt not found');

    // Deleting a receipt deletes its photo. A row removed while its image
    // stays on disk is the user's own financial record kept after they asked
    // for it to go.
    const stored = parseImageReference(receipt.imagePath);
    if (stored) {
      await this.storage.remove(userId, stored.id, stored.extension);
    }
  }

  // ------------------------------------------------------------ images ---

  /**
   * Stores one uploaded photo.
   *
   * The reference returned is relative (`receipts/images/<id>.<ext>`), not an
   * absolute URL: moving this server to another host should not invalidate
   * every receipt already saved.
   */
  async storeImage(
    userId: string,
    bytes?: Buffer,
  ): Promise<{ url: string }> {
    if (!bytes) {
      throw new BadRequestException('No photo was uploaded.');
    }

    const check = checkReceiptImage(bytes);
    if (!check.ok) throw new HttpException(check.message, check.status);

    const stored = await this.storage.save(userId, bytes, check.extension);
    return { url: imageReference(stored) };
  }

  /** Reads back one of this user's photos, by its `<id>.<ext>` filename. */
  async readImage(
    userId: string,
    file: string,
  ): Promise<StoredImageBytes | null> {
    const stored = parseImageReference(`receipts/images/${file}`);
    if (!stored) return null;

    return this.storage.read(userId, stored.id, stored.extension);
  }

  /** The bytes behind a receipt's stored reference, for the extractor. */
  async imageForExtraction(
    userId: string,
    reference: string,
  ): Promise<StoredImageBytes | null> {
    const stored = parseImageReference(reference);
    if (!stored) return null;

    return this.storage.read(userId, stored.id, stored.extension);
  }
}
