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
import { Transaction } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { PageResult } from '../common/pagination/page.dto';
import {
  CreateTransactionDto,
  RecentQueryDto,
  TotalsQueryDto,
  TransactionPageQueryDto,
  TransactionRangeQueryDto,
} from './dto/transaction.dto';
import { TransactionsService, TransactionTotals } from './transactions.service';

/** `TransactionRepository` in `lib/domain/repositories/`. */
@Controller('transactions')
export class TransactionsController {
  constructor(private readonly transactions: TransactionsService) {}

  @Get()
  page(
    @CurrentUser('id') userId: string,
    @Query() query: TransactionPageQueryDto,
  ): Promise<PageResult<Transaction>> {
    return this.transactions.page(userId, query);
  }

  // Declared before ':id' routes would be, so a literal path segment is never
  // read as an id.
  @Get('between')
  between(
    @CurrentUser('id') userId: string,
    @Query() query: TransactionRangeQueryDto,
  ): Promise<Transaction[]> {
    return this.transactions.between(userId, query);
  }

  @Get('recent')
  recent(
    @CurrentUser('id') userId: string,
    @Query() query: RecentQueryDto,
  ): Promise<Transaction[]> {
    return this.transactions.recent(userId, query.limit);
  }

  @Get('totals')
  totals(
    @CurrentUser('id') userId: string,
    @Query() query: TotalsQueryDto,
  ): Promise<TransactionTotals> {
    return this.transactions.totals(userId, query);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  create(
    @CurrentUser('id') userId: string,
    @Body() dto: CreateTransactionDto,
  ): Promise<Transaction> {
    return this.transactions.create(userId, dto);
  }

  @Delete(':id')
  @HttpCode(HttpStatus.OK)
  async remove(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.transactions.remove(userId, id);
    return null;
  }
}
