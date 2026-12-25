import { Body, Controller, HttpCode, HttpStatus, Post } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import {
  AiService,
  ChatAnswer,
  ExtractionResult,
  VoiceExtractionResult,
} from './ai.service';
import {
  ChatRequestDto,
  CoachNoteDto,
  PurchasePlanDto,
  ReceiptExtractionDto,
  SmsParseDto,
  VoiceExtractionDto,
} from './dto/ai.dto';

/**
 * Everything that calls a model.
 *
 * Rate-limited harder than the data routes: these cost money per call and are
 * the obvious thing to abuse with a stolen token.
 */
@Controller('ai')
@Throttle({ default: { limit: 20, ttl: 60_000 } })
export class AiController {
  constructor(private readonly ai: AiService) {}

  @Post('chat')
  @HttpCode(HttpStatus.OK)
  /**
   * One chat turn.
   *
   * May answer with a *proposal* — a change the assistant is asking to make.
   * It is never carried out here: the app shows it with Confirm and Cancel
   * and calls the ordinary write endpoint on approval (audit C2).
   */
  chat(
    @CurrentUser('id') userId: string,
    @Body() dto: ChatRequestDto,
  ): Promise<ChatAnswer> {
    return this.ai.chat(userId, dto);
  }

  @Post('receipts/extract')
  @HttpCode(HttpStatus.OK)
  extractReceipt(
    @CurrentUser('id') userId: string,
    @Body() dto: ReceiptExtractionDto,
  ): Promise<ExtractionResult> {
    return this.ai.extractReceipt(userId, dto);
  }

  @Post('sms/parse')
  @HttpCode(HttpStatus.OK)
  parseSms(
    @CurrentUser('id') userId: string,
    @Body() dto: SmsParseDto,
  ): Promise<ExtractionResult> {
    return this.ai.parseSms(userId, dto);
  }

  /**
   * Transcribes a voice note.
   *
   * Throttled harder than the rest: this is the most expensive call in the
   * API — a multi-megabyte upload plus audio tokens — and twenty a minute of
   * it is not normal use by anyone. The ceiling sits well above what a person
   * recording one transaction at a time would ever reach.
   */
  @Post('voice/extract')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 6, ttl: 60_000 } })
  extractVoice(
    @CurrentUser('id') userId: string,
    @Body() dto: VoiceExtractionDto,
  ): Promise<VoiceExtractionResult> {
    return this.ai.extractVoice(userId, dto);
  }

  @Post('tips/daily')
  @HttpCode(HttpStatus.OK)
  dailyTip(): Promise<{ text: string }> {
    return this.ai.dailyTip();
  }

  @Post('insights/coach-note')
  @HttpCode(HttpStatus.OK)
  coachNote(@Body() dto: CoachNoteDto): Promise<{ text: string }> {
    return this.ai.coachNote(dto);
  }

  @Post('purchase-plan')
  @HttpCode(HttpStatus.OK)
  purchasePlan(
    @CurrentUser('id') userId: string,
    @Body() dto: PurchasePlanDto,
  ): Promise<{ text: string }> {
    return this.ai.purchasePlan(userId, dto);
  }

  @Post('challenges/weekly')
  @HttpCode(HttpStatus.OK)
  weeklyChallenge(
    @CurrentUser('id') userId: string,
  ): Promise<{ text: string }> {
    return this.ai.weeklyChallenge(userId);
  }
}
