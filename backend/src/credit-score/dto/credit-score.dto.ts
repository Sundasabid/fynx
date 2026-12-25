import { Type } from 'class-transformer';
import {
  IsDateString,
  IsInt,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export class SaveSnapshotDto {
  @IsInt()
  @Min(0)
  @Max(100)
  overallScore!: number;

  @IsDateString()
  savedAt!: string;
}

export class SnapshotsQueryDto {
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(36)
  months: number = 6;
}

export class MonthKeyParamDto {
  /** 'yyyy-MM'. */
  @IsString()
  @Matches(/^\d{4}-(0[1-9]|1[0-2])$/, { message: 'Use the format yyyy-MM.' })
  monthKey!: string;
}

export class ReferralConsentDto {
  @IsInt()
  @Min(0)
  @Max(100)
  score!: number;

  @IsString()
  @MaxLength(40)
  band!: string;
}
