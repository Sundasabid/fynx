import {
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
import { BillingCycle } from '@prisma/client';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class CreateSubscriptionDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty({ message: 'Enter the subscription name.' })
  @MaxLength(120)
  name!: string;

  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(1, { message: 'Amount must be more than zero.' })
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor!: number;

  @IsDateString()
  nextDueDate!: string;

  @IsEnum(BillingCycle)
  cycle!: BillingCycle;

  @IsString()
  @IsNotEmpty({ message: 'Choose a category.' })
  @MaxLength(100)
  category!: string;
}

export class UpdateSubscriptionDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor?: number;

  @IsOptional()
  @IsDateString()
  nextDueDate?: string;

  @IsOptional()
  @IsEnum(BillingCycle)
  cycle?: BillingCycle;

  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(100)
  category?: string;
}
