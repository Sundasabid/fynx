import {
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import * as argon2 from 'argon2';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service';
import { DEFAULT_CATEGORIES } from '../categories/default-categories';
import { TokenPair, TokensService } from './tokens.service';
import {
  AwardPointsDto,
  SignInDto,
  SignUpDto,
  UpdateEmailDto,
  UpdateFinancialProfileDto,
  UpdatePreferencesDto,
  UpdateProfileDto,
} from './dto/auth.dto';

/** What `GET /me` returns, and what the app maps to `UserEntity`. */
export interface UserProfile {
  id: string;
  email: string;
  fullName: string | null;
  phoneNumber: string | null;
  photoUrl: string | null;
  bio: string | null;
  monthlyIncomeMinor: bigint | null;
  currency: string;
  onyxPoints: number;
  preferences: {
    autoScanReceipts: boolean;
    pushNotifications: boolean;
    emailReports: boolean;
  };
}

const PROFILE_SELECT = {
  id: true,
  email: true,
  fullName: true,
  phoneNumber: true,
  photoUrl: true,
  bio: true,
  monthlyIncomeMinor: true,
  currency: true,
  onyxPoints: true,
  preferences: {
    select: {
      autoScanReceipts: true,
      pushNotifications: true,
      emailReports: true,
    },
  },
} satisfies Prisma.UserSelect;

/** What each award is worth. The client never sends a figure (audit H9). */
const POINTS_BY_REASON: Record<string, number> = {
  challenge_accepted: 10,
  challenge_completed: 50,
};

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly tokens: TokensService,
  ) {}

  // ------------------------------------------------------------ sign up ---

  /**
   * Creates the account and its starting data, then sends a verification
   * link. **No session is returned**: the address has to be confirmed first,
   * which is what stops someone signing up with an address they do not own.
   */
  async signUp(dto: SignUpDto): Promise<void> {
    const passwordHash = await argon2.hash(dto.password, {
      type: argon2.argon2id,
    });

    try {
      await this.prisma.$transaction(async (tx) => {
        await tx.user.create({
          data: {
            id: dto.id,
            email: dto.email.toLowerCase(),
            passwordHash,
            fullName: dto.fullName.trim(),
            preferences: { create: {} },
            // Seeded here rather than on first read, so a brand-new user's
            // category list is never momentarily empty.
            categories: {
              create: DEFAULT_CATEGORIES.map((category) => ({
                id: randomUUID(),
                name: category.name,
                iconCodePoint: category.iconCodePoint,
                colorHex: category.colorHex,
                type: category.type,
                isDefault: true,
              })),
            },
          },
        });
      });
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        // Both the id and the email are unique. An id clash is a retry of a
        // request that already succeeded; an email clash is a real conflict.
        throw new ConflictException('That email is already registered');
      }
      throw error;
    }

    await this.issueVerificationLink(dto.id, dto.email);
  }

  // ------------------------------------------------------------ sign in ---

  async signIn(dto: SignInDto): Promise<TokenPair> {
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.toLowerCase() },
      select: {
        id: true,
        email: true,
        passwordHash: true,
        emailVerified: true,
        tokenVersion: true,
      },
    });

    // The same message and the same work either way: a faster "no such user"
    // than "wrong password" is enough to enumerate registered addresses, so
    // the hash is verified even when there is nothing to verify against.
    const passwordMatches = await argon2
      .verify(user?.passwordHash ?? DUMMY_HASH, dto.password)
      .catch(() => false);

    if (!user || !passwordMatches) {
      throw new UnauthorizedException('Email or password is incorrect');
    }

    if (!user.emailVerified) {
      // A distinct code, because the app turns this into its "resend
      // verification" screen rather than a generic failure.
      throw new ForbiddenException({
        message: 'Email address is not verified',
        code: 'email_not_verified',
      });
    }

    return this.tokens.issuePair(user);
  }

  // ------------------------------------------------------------ profile ---

  async profile(userId: string): Promise<UserProfile> {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: PROFILE_SELECT,
    });

    if (!user) throw new NotFoundException('User not found');

    return {
      ...user,
      preferences: user.preferences ?? {
        autoScanReceipts: true,
        pushNotifications: true,
        emailReports: false,
      },
    };
  }

  /** Writes only the fields present in the body (audit H3/H11). */
  async updateProfile(
    userId: string,
    dto: UpdateProfileDto,
  ): Promise<UserProfile> {
    await this.prisma.user.update({
      where: { id: userId },
      data: {
        ...(dto.fullName !== undefined && { fullName: dto.fullName.trim() }),
        ...(dto.phoneNumber !== undefined && { phoneNumber: dto.phoneNumber }),
        ...(dto.bio !== undefined && { bio: dto.bio }),
      },
    });

    return this.profile(userId);
  }

  async updateFinancialProfile(
    userId: string,
    dto: UpdateFinancialProfileDto,
  ): Promise<UserProfile> {
    await this.prisma.user.update({
      where: { id: userId },
      data: {
        ...(dto.monthlyIncomeMinor !== undefined && {
          monthlyIncomeMinor: BigInt(dto.monthlyIncomeMinor),
        }),
        ...(dto.currency !== undefined && {
          currency: dto.currency.toUpperCase(),
        }),
      },
    });

    return this.profile(userId);
  }

  async updatePreferences(
    userId: string,
    dto: UpdatePreferencesDto,
  ): Promise<UserProfile> {
    const { currency, ...preferences } = dto;

    await this.prisma.$transaction(async (tx) => {
      if (currency !== undefined) {
        await tx.user.update({
          where: { id: userId },
          data: { currency: currency.toUpperCase() },
        });
      }

      if (Object.keys(preferences).length > 0) {
        await tx.userPreferences.upsert({
          where: { userId },
          create: { userId, ...preferences },
          update: preferences,
        });
      }
    });

    return this.profile(userId);
  }

  /**
   * Changes the login address, after re-authenticating.
   *
   * The new address is not written until it is confirmed: writing it first
   * would lock the user out of an account they can no longer sign in to if
   * they mistyped it.
   */
  async updateEmail(userId: string, dto: UpdateEmailDto): Promise<void> {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { passwordHash: true },
    });
    if (!user) throw new NotFoundException('User not found');

    const matches = await argon2
      .verify(user.passwordHash, dto.password)
      .catch(() => false);
    if (!matches) throw new UnauthorizedException('Password is incorrect');

    const taken = await this.prisma.user.findUnique({
      where: { email: dto.newEmail.toLowerCase() },
      select: { id: true },
    });
    if (taken) throw new ConflictException('That email is already registered');

    await this.issueVerificationLink(userId, dto.newEmail, 'email_change');
  }

  // ------------------------------------------------------- onyx points ---

  /**
   * Awards points for a challenge action and performs the challenge's own
   * state change, in one transaction (audit H9).
   *
   * The client sends a reason and a challenge id, never an amount, and the
   * ledger's unique constraint means a retry cannot award the same thing
   * twice.
   */
  async awardPoints(userId: string, dto: AwardPointsDto): Promise<UserProfile> {
    const points = POINTS_BY_REASON[dto.reason];
    if (points === undefined) {
      throw new ForbiddenException('Unknown award reason');
    }

    const challenge = await this.prisma.challenge.findFirst({
      where: { id: dto.challengeId, userId },
      select: { id: true, isAccepted: true, isCompleted: true },
    });
    if (!challenge) throw new NotFoundException('Challenge not found');

    // The transition has to be legal: completing a challenge that was never
    // accepted, or re-completing one, must not pay out.
    if (dto.reason === 'challenge_accepted' && challenge.isAccepted) {
      throw new ConflictException('Challenge is already accepted');
    }
    if (dto.reason === 'challenge_completed') {
      if (!challenge.isAccepted) {
        throw new ConflictException('Challenge was never accepted');
      }
      if (challenge.isCompleted) {
        throw new ConflictException('Challenge is already completed');
      }
    }

    try {
      await this.prisma.$transaction(async (tx) => {
        await tx.onyxPointsLedger.create({
          data: {
            id: randomUUID(),
            userId,
            reason: dto.reason,
            challengeId: dto.challengeId,
            points,
          },
        });

        await tx.challenge.update({
          where: { id: dto.challengeId },
          data:
            dto.reason === 'challenge_accepted'
              ? { isAccepted: true }
              : { isCompleted: true, completedAt: new Date() },
        });

        await tx.user.update({
          where: { id: userId },
          data: { onyxPoints: { increment: points } },
        });
      });
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        throw new ConflictException('That award has already been granted');
      }
      throw error;
    }

    return this.profile(userId);
  }

  // --------------------------------------------------- email and resets ---

  /**
   * Always succeeds for a well-formed address, whether or not an account
   * exists, so the endpoint cannot be used to find out who is registered.
   */
  async requestPasswordReset(email: string): Promise<void> {
    const user = await this.prisma.user.findUnique({
      where: { email: email.toLowerCase() },
      select: { id: true },
    });

    if (!user) {
      this.logger.debug('Password reset requested for an unknown address');
      return;
    }

    await this.issueToken(user.id, 'password_reset');
    // TODO(mail): send the link. Until the mailer is wired, the token is
    // only in the database — it is deliberately never logged or returned.
  }

  async resendVerification(email: string, password: string): Promise<void> {
    const user = await this.prisma.user.findUnique({
      where: { email: email.toLowerCase() },
      select: { id: true, passwordHash: true, emailVerified: true },
    });

    const matches = await argon2
      .verify(user?.passwordHash ?? DUMMY_HASH, password)
      .catch(() => false);

    // Same silence as the reset endpoint: wrong credentials and an unknown
    // address look identical from outside.
    if (!user || !matches || user.emailVerified) return;

    await this.issueVerificationLink(user.id, email);
  }

  private async issueVerificationLink(
    userId: string,
    _email: string,
    purpose: 'email_verification' | 'email_change' = 'email_verification',
  ): Promise<void> {
    await this.issueToken(userId, purpose);
    // TODO(mail): send the link.
  }

  /**
   * Creates a single-use token and stores only its hash, so the database
   * cannot be read to mint a valid link.
   */
  private async issueToken(userId: string, purpose: string): Promise<string> {
    const token = randomBytes(32).toString('base64url');

    await this.prisma.verificationToken.create({
      data: {
        id: randomUUID(),
        userId,
        purpose,
        tokenHash: createHash('sha256').update(token).digest('hex'),
        expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000),
      },
    });

    return token;
  }
}

/**
 * An argon2 hash of a value nobody has, verified against when the user does
 * not exist, so sign-in takes the same time either way.
 */
const DUMMY_HASH =
  '$argon2id$v=19$m=65536,t=3,p=4$c29tZS1zYWx0LXZhbHVl$' +
  'T0hqUWpoc1hWbXBjVXRGa1dHaDBaMVZ6WkRka1oxVnpaRGRu';
