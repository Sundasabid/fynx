import {
  IsEnum,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
} from 'class-validator';
import { CategoryType } from '@prisma/client';

export class CreateCategoryDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty({ message: 'Enter a category name.' })
  @MaxLength(100)
  name!: string;

  /** A Flutter icon code point, as the app stores it: '0xe586'. */
  @IsString()
  @Matches(/^0x[0-9a-fA-F]{4,6}$/, { message: 'Invalid icon.' })
  iconCodePoint!: string;

  /** ARGB, as the app stores it: '0xFF4CAF50'. */
  @IsString()
  @Matches(/^0x[0-9a-fA-F]{8}$/, { message: 'Invalid colour.' })
  colorHex!: string;

  @IsEnum(CategoryType)
  type!: CategoryType;
}

/**
 * The type is deliberately absent: moving a category between expense and
 * income would silently change the meaning of every transaction already
 * filed under it.
 */
export class UpdateCategoryDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty({ message: 'Enter a category name.' })
  @MaxLength(100)
  name?: string;

  @IsOptional()
  @IsString()
  @Matches(/^0x[0-9a-fA-F]{4,6}$/, { message: 'Invalid icon.' })
  iconCodePoint?: string;

  @IsOptional()
  @IsString()
  @Matches(/^0x[0-9a-fA-F]{8}$/, { message: 'Invalid colour.' })
  colorHex?: string;
}
