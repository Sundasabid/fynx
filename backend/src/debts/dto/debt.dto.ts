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
import { DebtType } from '@prisma/client';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class CreateDebtDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty({ message: 'Enter a name.' })
  @MaxLength(120)
  personName!: string;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  phoneNumber?: string;

  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(1, { message: 'Amount must be more than zero.' })
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor!: number;

  @IsDateString()
  dateTime!: string;

  @IsEnum(DebtType)
  type!: DebtType;

  @IsOptional()
  @IsBoolean()
  isSettled?: boolean;
}

export class UpdateDebtDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  personName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  phoneNumber?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor?: number;

  @IsOptional()
  @IsDateString()
  dateTime?: string;

  @IsOptional()
  @IsBoolean()
  isSettled?: boolean;
}
