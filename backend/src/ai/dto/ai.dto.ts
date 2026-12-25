import {
  IsArray,
  IsDateString,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';
import { MessageRole } from '@prisma/client';
import { MAX_AMOUNT_MINOR } from '../../common/money';
import { MAX_VOICE_AUDIO_BASE64_LENGTH } from '../voice-audio';

export class ChatTurnDto {
  @IsEnum(MessageRole)
  role!: MessageRole;

  @IsString()
  @MaxLength(16000)
  text!: string;
}

export class ChatRequestDto {
  @IsString()
  @IsNotEmpty({ message: 'Type a message.' })
  @MaxLength(4000)
  message!: string;

  /**
   * The conversation so far. The financial context is **not** accepted from
   * the client — the server builds it (audit H12), so there is nothing here
   * for a caller to inflate.
   */
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ChatTurnDto)
  history?: ChatTurnDto[];
}

export class ReceiptExtractionDto {
  /** The uploaded image's URL, from `POST /receipts/images`. */
  @IsString()
  @IsNotEmpty()
  @MaxLength(2048)
  imageUrl!: string;
}

export class VoiceExtractionDto {
  /**
   * The recording, base64-encoded.
   *
   * `MaxLength` is the first gate and the cheapest: it rejects an oversized
   * payload before `checkVoiceAudio` looks at a single byte of it. The body
   * parser's own ceiling for this route (see `main.ts`) stops anything larger
   * still from being read into memory at all.
   */
  @IsString()
  @IsNotEmpty()
  @MaxLength(MAX_VOICE_AUDIO_BASE64_LENGTH, {
    message: 'That recording is too long. Try a shorter one.',
  })
  audio!: string;

  /** Checked against the allow-list in `voice-audio.ts`, not here. */
  @IsString()
  @IsNotEmpty()
  @MaxLength(100)
  mimeType!: string;
}

export class SmsParseDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(4000)
  rawText!: string;
}

export class PurchasePlanDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(160)
  purchaseName!: string;

  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(1)
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor!: number;

  @IsDateString()
  targetDate!: string;
}

export class CoachNoteDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(2000)
  insightSummary!: string;
}
