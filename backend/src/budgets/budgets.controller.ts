import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
} from '@nestjs/common';
import { Budget } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { BudgetsService } from './budgets.service';
import { SaveBudgetDto, UpdateSpentDto } from './dto/budget.dto';

/** `BudgetRepository` in `lib/domain/repositories/`. */
@Controller('budgets')
export class BudgetsController {
  constructor(private readonly budgets: BudgetsService) {}

  @Get()
  list(@CurrentUser('id') userId: string): Promise<Budget[]> {
    return this.budgets.list(userId);
  }

  @Put(':id')
  @HttpCode(HttpStatus.OK)
  save(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
    @Body() dto: SaveBudgetDto,
  ): Promise<Budget> {
    // The path is the id of record; the body's id has to agree with it.
    return this.budgets.save(userId, { ...dto, id });
  }

  @Patch('by-category/:category/spent')
  setSpent(
    @CurrentUser('id') userId: string,
    @Param('category') category: string,
    @Body() dto: UpdateSpentDto,
  ): Promise<Budget[]> {
    return this.budgets.setSpent(userId, category, dto);
  }

  /**
   * Recomputes from the ledger rather than taking a figure. This is the
   * endpoint to reach for when a budget looks wrong.
   */
  @Post('by-category/:category/recompute')
  @HttpCode(HttpStatus.OK)
  recompute(
    @CurrentUser('id') userId: string,
    @Param('category') category: string,
  ): Promise<Budget[]> {
    return this.budgets.recomputeSpent(userId, category);
  }

  @Delete(':id')
  async remove(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.budgets.remove(userId, id);
    return null;
  }
}
