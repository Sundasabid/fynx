import {
  IsIn,
  IsInt,
  IsNotEmpty,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class SaveBudgetDto {
  @IsUUID('4')
  id!: string;

  @IsString()
  @IsNotEmpty({ message: 'Choose a category.' })
  @MaxLength(100)
  category!: string;

  /** Paise. */
  @IsInt({ message: 'Limit must be a whole number of paise.' })
  @Min(1, { message: 'Set a limit above zero.' })
  @Max(Number(MAX_AMOUNT_MINOR))
  limitMinor!: number;

  @IsIn(['Monthly', 'Weekly'], { message: 'Choose Monthly or Weekly.' })
  period!: 'Monthly' | 'Weekly';
}

/**
 * Sets `spentMinor` to an absolute figure, for recomputation or correction.
 *
 * Absolute rather than an increment on purpose: the increment path is the one
 * that can drift out of step with the ledger, and the server is the first
 * place able to recompute what the figure should actually be.
 */
export class UpdateSpentDto {
  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(0)
  @Max(Number(MAX_AMOUNT_MINOR))
  spentMinor!: number;
}
