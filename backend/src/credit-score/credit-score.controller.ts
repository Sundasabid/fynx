import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  Post,
  Put,
  Query,
} from '@nestjs/common';
import { CreditScoreSnapshot } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { CreditScoreService } from './credit-score.service';
import {
  MonthKeyParamDto,
  ReferralConsentDto,
  SaveSnapshotDto,
  SnapshotsQueryDto,
} from './dto/credit-score.dto';

/** `CreditScoreRepository` in `lib/domain/repositories/`. */
@Controller('credit-score')
export class CreditScoreController {
  constructor(private readonly creditScore: CreditScoreService) {}

  @Get('snapshots')
  recent(
    @CurrentUser('id') userId: string,
    @Query() query: SnapshotsQueryDto,
  ): Promise<CreditScoreSnapshot[]> {
    return this.creditScore.recent(userId, query.months);
  }

  @Put('snapshots/:monthKey')
  @HttpCode(HttpStatus.OK)
  save(
    @CurrentUser('id') userId: string,
    @Param() params: MonthKeyParamDto,
    @Body() dto: SaveSnapshotDto,
  ): Promise<CreditScoreSnapshot> {
    return this.creditScore.save(userId, params.monthKey, dto);
  }

  @Post('referral-consent')
  @HttpCode(HttpStatus.OK)
  async saveReferralConsent(
    @CurrentUser('id') userId: string,
    @Body() dto: ReferralConsentDto,
  ): Promise<null> {
    await this.creditScore.saveReferralConsent(userId, dto);
    return null;
  }
}
