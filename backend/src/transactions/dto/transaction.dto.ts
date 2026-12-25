import { Type } from 'class-transformer';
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
import { TransactionSource } from '@prisma/client';
import { PageQueryDto } from '../../common/pagination/page.dto';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class CreateTransactionDto {
  /** Client-generated, because a transaction can be entered offline. */
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty({ message: 'Enter who it was paid to.' })
  @MaxLength(200)
  merchant!: string;

  /** Must be one of this user's own categories; checked in the service. */
  @IsString()
  @IsNotEmpty({ message: 'Choose a category.' })
  @MaxLength(100)
  category!: string;

  /**
   * Paise, not rupees. An integer here is the whole point of the minor-unit
   * decision: a decimal would reintroduce the rounding this avoids, so one
   * is rejected rather than rounded.
   */
  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(1, { message: 'Amount must be more than zero.' })
  @Max(Number(MAX_AMOUNT_MINOR), { message: 'That amount is too large.' })
  amountMinor!: number;

  @IsDateString({}, { message: 'Enter a valid date.' })
  dateTime!: string;

  @IsString()
  @IsNotEmpty({ message: 'Choose a payment method.' })
  @MaxLength(60)
  paymentMethod!: string;

  @IsEnum(TransactionSource)
  source!: TransactionSource;

  @IsBoolean()
  isIncome!: boolean;

  @IsOptional()
  @IsUUID('4')
  receiptId?: string;

  @IsOptional()
  @IsUUID('4')
  smsRecordId?: string;

  @IsOptional()
  @IsUUID('4')
  voiceRecordId?: string;
}

/**
 * `TransactionFilter` from
 * `lib/domain/repositories/transaction_repository.dart`, as query
 * parameters. Every field optional; an empty filter means everything,
 * newest first.
 */
export class TransactionPageQueryDto extends PageQueryDto {
  /** Matched against merchant, category and payment method. */
  @IsOptional()
  @IsString()
  @MaxLength(100)
  search?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  category?: string;

  @IsOptional()
  @IsEnum(TransactionSource)
  source?: TransactionSource;

  @IsOptional()
  @IsDateString()
  from?: string;

  @IsOptional()
  @IsDateString()
  to?: string;
}

/** `getTransactionsBetween`: one date window, not paginated. */
export class TransactionRangeQueryDto {
  @IsDateString()
  from!: string;

  @IsDateString()
  to!: string;

  @IsOptional()
  @Type(() => Boolean)
  @IsBoolean()
  isIncome?: boolean;

  /**
   * Caps the window so an unusually busy period still cannot pull down an
   * unbounded number of rows (CLAUDE.md never-ignore rule 2).
   */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(1000)
  limit?: number;
}

export class RecentQueryDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;
}

export class TotalsQueryDto {
  @IsDateString()
  from!: string;

  @IsDateString()
  to!: string;
}
