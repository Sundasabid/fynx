import {
  IsDateString,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class SavePlannedPurchaseDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty({ message: 'Name what you are saving for.' })
  @MaxLength(160)
  name!: string;

  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(1)
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor!: number;

  @IsDateString()
  targetDate!: string;

  @IsDateString()
  createdAt!: string;

  @IsOptional()
  @IsString()
  @MaxLength(4000)
  aiAdvice?: string;
}

/**
 * `isAccepted`, `isCompleted`, `completedAt` and the points are all absent on
 * purpose: they are server-owned, and the validation pipe strips anything a
 * client sends that is not declared here (audit H9).
 */
export class SaveChallengeDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  title!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(1000)
  description!: string;

  @IsDateString()
  weekStart!: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(Number(MAX_AMOUNT_MINOR))
  savingsAmountMinor?: number;
}
