import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Patch,
  Post,
} from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import {
  AuthenticatedUser,
  CurrentUser,
} from '../common/decorators/current-user.decorator';
import { Public } from '../common/decorators/public.decorator';
import { AuthService, UserProfile } from './auth.service';
import { TokenPair, TokensService } from './tokens.service';
import {
  AwardPointsDto,
  PasswordResetRequestDto,
  RefreshDto,
  ResendVerificationDto,
  SignInDto,
  SignUpDto,
  UpdateEmailDto,
  UpdateFinancialProfileDto,
  UpdatePreferencesDto,
  UpdateProfileDto,
} from './dto/auth.dto';

/**
 * Auth and the signed-in user's own profile — `AuthRepository` in
 * `lib/domain/repositories/auth_repository.dart`.
 *
 * The rate limits are tighter here than anywhere else because these are the
 * routes worth attacking: sign-in for password guessing, the reset and resend
 * routes for mail flooding.
 */
@Controller()
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly tokens: TokensService,
  ) {}

  // ----------------------------------------------------------- public ---

  @Public()
  @Post('auth/signup')
  @HttpCode(HttpStatus.CREATED)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  async signUp(@Body() dto: SignUpDto): Promise<{ data: null; message: string }> {
    await this.auth.signUp(dto);
    // No session: the address has to be verified before a sign-in succeeds.
    return {
      data: null,
      message: 'Account created. Check your email to verify the address.',
    };
  }

  @Public()
  @Post('auth/login')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  signIn(@Body() dto: SignInDto): Promise<TokenPair> {
    return this.auth.signIn(dto);
  }

  @Public()
  @Post('auth/refresh')
  @HttpCode(HttpStatus.OK)
  refresh(@Body() dto: RefreshDto): Promise<TokenPair> {
    return this.tokens.rotate(dto.refreshToken);
  }

  @Public()
  @Post('auth/password-reset')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 3, ttl: 60_000 } })
  async requestPasswordReset(
    @Body() dto: PasswordResetRequestDto,
  ): Promise<{ data: null; message: string }> {
    await this.auth.requestPasswordReset(dto.email);
    // The same answer whether or not the address is registered, so this
    // cannot be used to enumerate accounts.
    return {
      data: null,
      message: 'If that address has an account, a reset link is on its way.',
    };
  }

  @Public()
  @Post('auth/resend-verification')
  @HttpCode(HttpStatus.OK)
  @Throttle({ default: { limit: 3, ttl: 60_000 } })
  async resendVerification(
    @Body() dto: ResendVerificationDto,
  ): Promise<{ data: null; message: string }> {
    await this.auth.resendVerification(dto.email, dto.password);
    return { data: null, message: 'Verification email sent.' };
  }

  // -------------------------------------------------------- protected ---

  @Post('auth/logout')
  @HttpCode(HttpStatus.OK)
  async signOut(@Body() dto: RefreshDto): Promise<null> {
    await this.tokens.revokeOne(dto.refreshToken);
    return null;
  }

  @Post('auth/revoke-all')
  @HttpCode(HttpStatus.OK)
  async revokeAll(
    @CurrentUser('id') userId: string,
  ): Promise<{ data: null; message: string }> {
    await this.tokens.revokeAll(userId);
    return { data: null, message: 'Signed out on every device.' };
  }

  @Get('me')
  profile(@CurrentUser() user: AuthenticatedUser): Promise<UserProfile> {
    return this.auth.profile(user.id);
  }

  @Patch('me')
  updateProfile(
    @CurrentUser('id') userId: string,
    @Body() dto: UpdateProfileDto,
  ): Promise<UserProfile> {
    return this.auth.updateProfile(userId, dto);
  }

  @Patch('me/financial-profile')
  updateFinancialProfile(
    @CurrentUser('id') userId: string,
    @Body() dto: UpdateFinancialProfileDto,
  ): Promise<UserProfile> {
    return this.auth.updateFinancialProfile(userId, dto);
  }

  @Patch('me/preferences')
  updatePreferences(
    @CurrentUser('id') userId: string,
    @Body() dto: UpdatePreferencesDto,
  ): Promise<UserProfile> {
    return this.auth.updatePreferences(userId, dto);
  }

  @Patch('me/email')
  @Throttle({ default: { limit: 3, ttl: 60_000 } })
  async updateEmail(
    @CurrentUser('id') userId: string,
    @Body() dto: UpdateEmailDto,
  ): Promise<{ data: null; message: string }> {
    await this.auth.updateEmail(userId, dto);
    return {
      data: null,
      message: 'Confirm the change from the link sent to the new address.',
    };
  }

  @Post('me/onyx-points')
  @HttpCode(HttpStatus.OK)
  awardPoints(
    @CurrentUser('id') userId: string,
    @Body() dto: AwardPointsDto,
  ): Promise<UserProfile> {
    return this.auth.awardPoints(userId, dto);
  }
}
