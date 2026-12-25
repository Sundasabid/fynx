import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  HttpStatus,
  NotFoundException,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  Res,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { Receipt } from '@prisma/client';
import { Throttle } from '@nestjs/throttler';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { RawResponse } from '../common/decorators/raw-response.decorator';
import { PageQueryDto, PageResult } from '../common/pagination/page.dto';
import { CreateReceiptDto } from './dto/receipt.dto';
import { ReceiptsService, ReceiptTotals } from './receipts.service';
import { MAX_IMAGE_BYTES } from './receipt-images';

/** `ReceiptRepository` in `lib/domain/repositories/`. */
@Controller('receipts')
export class ReceiptsController {
  constructor(private readonly receipts: ReceiptsService) {}

  @Get()
  page(
    @CurrentUser('id') userId: string,
    @Query() query: PageQueryDto,
  ): Promise<PageResult<Receipt>> {
    return this.receipts.page(userId, query);
  }

  @Get('totals')
  totals(@CurrentUser('id') userId: string): Promise<ReceiptTotals> {
    return this.receipts.totals(userId);
  }

  /**
   * Stores a receipt photo and returns the reference to save on the receipt.
   *
   * This is audit H10: a device path in the database leaves every receipt
   * image behind on a reinstall. Multipart rather than base64, so the bytes
   * are not inflated by a third on the way up someone's mobile data.
   *
   * Multer's own limit is the first gate — it stops reading at the cap rather
   * than buffering a gigabyte and then refusing it — and `checkReceiptImage`
   * is the second, because a size limit says nothing about what the bytes
   * are.
   */
  @Post('images')
  @HttpCode(HttpStatus.CREATED)
  // Upload-shaped work, so a much tighter ceiling than the API's default.
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @UseInterceptors(
    FileInterceptor('image', {
      limits: { fileSize: MAX_IMAGE_BYTES, files: 1 },
    }),
  )
  uploadImage(
    @CurrentUser('id') userId: string,
    @UploadedFile() file?: Express.Multer.File,
  ): Promise<{ url: string }> {
    return this.receipts.storeImage(userId, file?.buffer);
  }

  /**
   * Serves one of the caller's own receipt photos.
   *
   * Authenticated like every other route, and scoped to the caller's own
   * folder, so there is no ownership check to forget: an id belonging to
   * someone else is simply not found. An unguessable id would not have been
   * enough on its own (CLAUDE.md §8).
   */
  @Get('images/:file')
  @RawResponse()
  // A receipt is the user's own financial record: it may sit in their
  // browser's cache but never in a shared one.
  @Header('cache-control', 'private, max-age=86400')
  // The bytes were sniffed on the way in, but a stored file is still only
  // ever rendered, never run, and never framed by another site.
  @Header('x-content-type-options', 'nosniff')
  @Header('content-disposition', 'inline')
  async image(
    @CurrentUser('id') userId: string,
    @Param('file') file: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<Buffer> {
    const found = await this.receipts.readImage(userId, file);
    if (!found) throw new NotFoundException('Image not found');

    response.type(found.mimeType);
    return found.bytes;
  }

  @Get(':id')
  byId(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<Receipt> {
    return this.receipts.byId(userId, id);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  create(
    @CurrentUser('id') userId: string,
    @Body() dto: CreateReceiptDto,
  ): Promise<Receipt> {
    return this.receipts.create(userId, dto);
  }

  @Delete(':id')
  async remove(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.receipts.remove(userId, id);
    return null;
  }
}
