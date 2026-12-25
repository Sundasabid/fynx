import {
  IsDateString,
  IsInt,
  IsNotEmpty,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { MAX_AMOUNT_MINOR } from '../../common/money';

export class CreateReceiptDto {
  @IsUUID('4')
  id!: string;

  /**
   * A URL from `POST /receipts/images`, not a device file path.
   *
   * The old Firestore rows stored the local path, so every image died with
   * the install and left a row pointing at nothing (audit H10).
   */
  @IsString()
  @IsNotEmpty({ message: 'Upload the image first.' })
  @MaxLength(2048)
  imagePath!: string;

  @IsString()
  @IsNotEmpty({ message: 'Enter the merchant.' })
  @MaxLength(200)
  merchantName!: string;

  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(1)
  @Max(Number(MAX_AMOUNT_MINOR))
  amountMinor!: number;

  @IsString()
  @IsNotEmpty({ message: 'Choose a category.' })
  @MaxLength(100)
  category!: string;

  @IsDateString()
  dateTime!: string;
}
