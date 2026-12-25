import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { Receipt } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { PageQueryDto, PageResult } from '../common/pagination/page.dto';
import { CreateReceiptDto } from './dto/receipt.dto';
import { ReceiptsService, ReceiptTotals } from './receipts.service';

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
