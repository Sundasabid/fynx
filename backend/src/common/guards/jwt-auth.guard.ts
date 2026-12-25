import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import { Request } from 'express';
import { AuthenticatedUser } from '../decorators/current-user.decorator';
import { IS_PUBLIC_KEY } from '../decorators/public.decorator';
import { PrismaService } from '../../prisma/prisma.service';

interface AccessTokenPayload {
  sub: string;
  email: string;
  tv: number;
}

/**
 * Verifies the bearer token and puts the user on the request.
 *
 * Registered globally in `AppModule`, so a new route is protected by default
 * and has to opt out with `@Public()`. The other way round — remembering to
 * add a guard to each route — is how an endpoint ends up unauthenticated by
 * omission, which is exactly what audit H1 found.
 */
@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly jwt: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
    private readonly reflector: Reflector,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;

    const request = context.switchToHttp().getRequest<Request>();
    const token = bearerTokenOf(request);
    if (!token) throw new UnauthorizedException('Missing access token');

    let payload: AccessTokenPayload;
    try {
      payload = await this.jwt.verifyAsync<AccessTokenPayload>(token, {
        secret: this.config.getOrThrow<string>('JWT_ACCESS_SECRET'),
      });
    } catch {
      // Expired, malformed or signed with the wrong key: all the same 401 to
      // the caller. The app refreshes once and signs out if that fails.
      throw new UnauthorizedException('Invalid access token');
    }

    // The token version is what makes "log out of all devices" immediate: the
    // user row's version is bumped, so every token minted before that stops
    // verifying without a blocklist of live tokens to maintain.
    const user = await this.prisma.user.findUnique({
      where: { id: payload.sub },
      select: { id: true, email: true, tokenVersion: true },
    });

    if (!user || user.tokenVersion !== payload.tv) {
      throw new UnauthorizedException('Session is no longer valid');
    }

    (request as Request & { user: AuthenticatedUser }).user = {
      id: user.id,
      email: user.email,
      tokenVersion: user.tokenVersion,
    };

    return true;
  }
}

function bearerTokenOf(request: Request): string | null {
  const header = request.headers.authorization;
  if (!header) return null;

  const [scheme, value] = header.split(' ');
  if (scheme?.toLowerCase() !== 'bearer' || !value) return null;

  return value.trim();
}
