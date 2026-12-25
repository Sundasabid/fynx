import {
  IsBoolean,
  IsEmail,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { MAX_AMOUNT_MINOR } from '../../common/money';

/**
 * Validation here never replaces the app's own: the app validates for a good
 * experience, the server validates because it is the only side that cannot
 * be bypassed (CLAUDE.md section 9).
 */
export class SignUpDto {
  /** Client-generated, because an account can be started offline. */
  @IsUUID('4')
  id!: string;

  @IsEmail({}, { message: 'Enter a valid email address.' })
  @MaxLength(254)
  email!: string;

  /**
   * Long rather than complex: length is what resists guessing, while
   * character-class rules mostly produce `Password1!`.
   */
  @IsString()
  @MinLength(10, { message: 'Use at least 10 characters.' })
  @MaxLength(256)
  password!: string;

  @IsString()
  @IsNotEmpty({ message: 'Enter your name.' })
  @MaxLength(120)
  fullName!: string;
}

export class SignInDto {
  @IsEmail({}, { message: 'Enter a valid email address.' })
  email!: string;

  @IsString()
  @IsNotEmpty({ message: 'Enter your password.' })
  password!: string;
}

export class RefreshDto {
  @IsString()
  @IsNotEmpty()
  refreshToken!: string;
}

export class PasswordResetRequestDto {
  @IsEmail({}, { message: 'Enter a valid email address.' })
  email!: string;
}

export class ResendVerificationDto {
  @IsEmail()
  email!: string;

  @IsString()
  @IsNotEmpty()
  password!: string;
}

export class UpdateProfileDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty({ message: 'Enter your name.' })
  @MaxLength(120)
  fullName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  phoneNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  bio?: string;
}

export class UpdateFinancialProfileDto {
  @IsOptional()
  @IsInt({ message: 'Amount must be a whole number of paise.' })
  @Min(0)
  @Max(Number(MAX_AMOUNT_MINOR))
  monthlyIncomeMinor?: number;

  @IsOptional()
  @IsString()
  @Length(3, 3, { message: 'Use a three-letter currency code.' })
  currency?: string;
}

export class UpdatePreferencesDto {
  @IsOptional()
  @IsString()
  @Length(3, 3)
  currency?: string;

  @IsOptional()
  @IsBoolean()
  autoScanReceipts?: boolean;

  @IsOptional()
  @IsBoolean()
  pushNotifications?: boolean;

  @IsOptional()
  @IsBoolean()
  emailReports?: boolean;
}

export class UpdateEmailDto {
  @IsEmail({}, { message: 'Enter a valid email address.' })
  newEmail!: string;

  /** Re-authentication: changing the login address is a sensitive action. */
  @IsString()
  @IsNotEmpty({ message: 'Enter your current password.' })
  password!: string;
}

/**
 * The reason an award is being claimed. The client never sends an amount —
 * the server decides what each reason is worth (audit H9).
 */
export class AwardPointsDto {
  @IsString()
  @IsNotEmpty()
  reason!: 'challenge_accepted' | 'challenge_completed';

  @IsUUID('4')
  challengeId!: string;
}
