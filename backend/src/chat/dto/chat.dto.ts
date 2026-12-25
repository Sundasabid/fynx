import {
  IsBoolean,
  IsDateString,
  IsEnum,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';
import { MessageRole } from '@prisma/client';

export class CreateSessionDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  title!: string;
}

export class UpdateSessionDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  title?: string;

  @IsOptional()
  @IsBoolean()
  isPinned?: boolean;
}

export class SaveMessageDto {
  @IsUUID('4')
  id!: string;

  @IsEnum(MessageRole)
  role!: MessageRole;

  @IsString()
  @IsNotEmpty()
  @MaxLength(16000)
  text!: string;

  @IsDateString()
  createdAt!: string;
}
