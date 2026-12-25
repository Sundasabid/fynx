import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service';

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
}

/**
 * Mints, rotates and revokes tokens.
 *
 * Shape of the scheme, and why:
 *
 * - The **access token** is a short-lived JWT carrying the user id, the email
 *   and the token version. Nothing reads the database to check it except the
 *   version lookup in the guard.
 * - The **refresh token** is a random 256-bit string, not a JWT. It is
 *   long-lived, so it is the one worth stealing; keeping it opaque means a
 *   stolen copy reveals nothing, and storing only its hash means a database
 *   leak does not hand over live sessions.
 * - Access and refresh are signed with **different secrets**, so a leaked
 *   access secret cannot be used to mint refresh tokens.
 * - Refreshing **rotates**: the old refresh token is revoked as the new one is
 *   issued, both in the same database transaction.
 */
@Injectable()
export class TokensService {
  constructor(
    private readonly jwt: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  async issuePair(user: {
    id: string;
    email: string;
    tokenVersion: number;
  }): Promise<TokenPair> {
    const accessToken = await this.jwt.signAsync(
      { sub: user.id, email: user.email, tv: user.tokenVersion },
      {
        secret: this.config.getOrThrow<string>('JWT_ACCESS_SECRET'),
        // Seconds rather than the '15m' string: jsonwebtoken's own type for
        // the string form is a template literal union that a config value
        // cannot satisfy, and seconds are unambiguous anyway.
        expiresIn: this.accessTtlSeconds(),
      },
    );

    const refreshToken = randomBytes(32).toString('base64url');

    await this.prisma.refreshToken.create({
      data: {
        id: randomUUID(),
        userId: user.id,
        tokenHash: hash(refreshToken),
        expiresAt: this.refreshExpiry(),
      },
    });

    return { accessToken, refreshToken };
  }

  /**
   * Verifies a refresh token and issues a new pair, revoking the one used.
   *
   * Reuse of an already-revoked token is treated as a stolen token rather
   * than a mistake: every session for that user is revoked, because the
   * alternative is letting an attacker keep refreshing alongside the real
   * user indefinitely.
   */
  async rotate(refreshToken: string): Promise<TokenPair> {
    const tokenHash = hash(refreshToken);

    const stored = await this.prisma.refreshToken.findFirst({
      where: { tokenHash },
      include: {
        user: { select: { id: true, email: true, tokenVersion: true } },
      },
    });

    if (!stored) throw new UnauthorizedException('Invalid refresh token');

    if (stored.revokedAt) {
      await this.revokeAll(stored.userId);
      throw new UnauthorizedException('Session is no longer valid');
    }

    if (stored.expiresAt.getTime() <= Date.now()) {
      throw new UnauthorizedException('Session has expired');
    }

    // Revoke and re-issue together: a crash between the two must not leave
    // the user with no usable token at all.
    const [, pair] = await this.prisma.$transaction(async (tx) => {
      const revoked = await tx.refreshToken.update({
        where: { id: stored.id },
        data: { revokedAt: new Date() },
      });

      const accessToken = await this.jwt.signAsync(
        {
          sub: stored.user.id,
          email: stored.user.email,
          tv: stored.user.tokenVersion,
        },
        {
          secret: this.config.getOrThrow<string>('JWT_ACCESS_SECRET'),
          // Seconds rather than the '15m' string: jsonwebtoken's own type for
        // the string form is a template literal union that a config value
        // cannot satisfy, and seconds are unambiguous anyway.
        expiresIn: this.accessTtlSeconds(),
        },
      );

      const nextRefresh = randomBytes(32).toString('base64url');
      await tx.refreshToken.create({
        data: {
          id: randomUUID(),
          userId: stored.user.id,
          tokenHash: hash(nextRefresh),
          expiresAt: this.refreshExpiry(),
        },
      });

      return [revoked, { accessToken, refreshToken: nextRefresh }] as const;
    });

    return pair;
  }

  /** Signs this one device out. */
  async revokeOne(refreshToken: string): Promise<void> {
    await this.prisma.refreshToken.updateMany({
      where: { tokenHash: hash(refreshToken), revokedAt: null },
      data: { revokedAt: new Date() },
    });
  }

  /**
   * "Log out of all devices": revokes every refresh token and bumps the
   * user's token version so outstanding *access* tokens stop verifying too.
   * Without the version bump the user would stay signed in elsewhere until
   * the last access token expired.
   */
  async revokeAll(userId: string): Promise<void> {
    await this.prisma.$transaction([
      this.prisma.refreshToken.updateMany({
        where: { userId, revokedAt: null },
        data: { revokedAt: new Date() },
      }),
      this.prisma.user.update({
        where: { id: userId },
        data: { tokenVersion: { increment: 1 } },
      }),
    ]);
  }

  private accessTtlSeconds(): number {
    const ttl = this.config.get<string>('JWT_ACCESS_TTL') ?? '15m';
    return Math.floor(parseDuration(ttl) / 1000);
  }

  private refreshExpiry(): Date {
    const ttl = this.config.get<string>('JWT_REFRESH_TTL') ?? '30d';
    return new Date(Date.now() + parseDuration(ttl));
  }
}

/**
 * SHA-256 rather than a password hash: a 256-bit random token has no
 * guessable structure, so there is nothing for a slow hash to protect
 * against, and refresh runs on every app start.
 */
function hash(token: string): string {
  return createHash('sha256').update(token).digest('hex');
}

/** Accepts `15m`, `7d`, `12h`, `30s`. */
export function parseDuration(value: string): number {
  const match = /^(\d+)([smhd])$/.exec(value.trim());
  if (!match) {
    throw new Error(`Invalid duration: ${value}`);
  }

  const amount = Number(match[1]);
  const unit = match[2] as 's' | 'm' | 'h' | 'd';

  const multiplier = { s: 1_000, m: 60_000, h: 3_600_000, d: 86_400_000 }[unit];
  return amount * multiplier;
}
