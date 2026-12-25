import {
  IsDateString,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class CreateVaultDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty({ message: 'Name this vault.' })
  @MaxLength(120)
  name!: string;

  @IsInt({ message: 'Target must be a whole number of paise.' })
  @Min(1, { message: 'Set a target above zero.' })
  @Max(Number(MAX_AMOUNT_MINOR))
  targetAmountMinor!: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(Number(MAX_AMOUNT_MINOR))
  savedAmountMinor?: number;

  @IsString()
  @Matches(/^#?[0-9a-fA-F]{6,8}$/, { message: 'Invalid colour.' })
  colorHex!: string;

  @IsString()
  @MaxLength(60)
  iconName!: string;

  @IsDateString()
  createdAt!: string;
}

export class UpdateVaultDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name?: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(Number(MAX_AMOUNT_MINOR))
  targetAmountMinor?: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(Number(MAX_AMOUNT_MINOR))
  savedAmountMinor?: number;

  @IsOptional()
  @IsString()
  @Matches(/^#?[0-9a-fA-F]{6,8}$/)
  colorHex?: string;

  @IsOptional()
  @IsString()
  @MaxLength(60)
  iconName?: string;
}
