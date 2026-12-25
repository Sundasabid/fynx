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
} from '@nestjs/common';
import { Challenge, PlannedPurchase } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { CopilotService } from './copilot.service';
import {
  SaveChallengeDto,
  SavePlannedPurchaseDto,
} from './dto/copilot.dto';

/** `CopilotRepository` in `lib/domain/repositories/`. */
@Controller()
export class CopilotController {
  constructor(private readonly copilot: CopilotService) {}

  @Get('purchases')
  listPurchases(
    @CurrentUser('id') userId: string,
  ): Promise<PlannedPurchase[]> {
    return this.copilot.listPurchases(userId);
  }

  @Post('purchases')
  @HttpCode(HttpStatus.OK)
  savePurchase(
    @CurrentUser('id') userId: string,
    @Body() dto: SavePlannedPurchaseDto,
  ): Promise<PlannedPurchase> {
    return this.copilot.savePurchase(userId, dto);
  }

  @Delete('purchases/:id')
  async removePurchase(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.copilot.removePurchase(userId, id);
    return null;
  }

  @Get('challenges')
  listChallenges(@CurrentUser('id') userId: string): Promise<Challenge[]> {
    return this.copilot.listChallenges(userId);
  }

  @Post('challenges')
  @HttpCode(HttpStatus.OK)
  saveChallenge(
    @CurrentUser('id') userId: string,
    @Body() dto: SaveChallengeDto,
  ): Promise<Challenge> {
    return this.copilot.saveChallenge(userId, dto);
  }

  @Delete('challenges/:id')
  async removeChallenge(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.copilot.removeChallenge(userId, id);
    return null;
  }
}
