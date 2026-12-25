import {
  IsBoolean,
  IsDateString,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { ForwardedSmsStatus } from '@prisma/client';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class CreateForwardedSmsDto {
  @IsUUID('4')
  id!: string;

  /**
   * The user's own bank message. Stored so they can review what was
   * submitted and what came of it — and never logged (audit L9).
   */
  @IsString()
  @IsNotEmpty()
  @MaxLength(4000)
  rawText!: string;

  @IsEnum(ForwardedSmsStatus)
  status!: ForwardedSmsStatus;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  merchantName?: string;

  @IsOptional()
  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(0)
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor?: number;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  category?: string;

  @IsOptional()
  @IsBoolean()
  isIncome?: boolean;

  @IsDateString()
  dateTime!: string;

  @IsOptional()
  @IsUUID('4')
  transactionId?: string;
}
