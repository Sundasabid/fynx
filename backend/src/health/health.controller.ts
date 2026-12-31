import {
  Controller,
  Get,
  HttpStatus,
  Res,
  VERSION_NEUTRAL,
} from '@nestjs/common';
import { Response } from 'express';
import { Throttle } from '@nestjs/throttler';
import { Public } from '../common/decorators/public.decorator';
import { RawResponse } from '../common/decorators/raw-response.decorator';
import { PrismaService } from '../prisma/prisma.service';

/**
 * What a host asks before it sends traffic to a new container.
 *
 * Deliberately outside the response envelope and outside versioning: a load
 * balancer reads the status code, not a body, and a health check that moves
 * with the API version is a health check that breaks on the next version.
 *
 * It says whether the database answers and nothing else. A failing check must
 * not tell the internet which host, which user or which query failed.
 */
@Controller({ path: '', version: VERSION_NEUTRAL })
export class HealthController {
  constructor(private readonly prisma: PrismaService) {}

  @Public()
  @RawResponse()
  @Get('health')
  // A health check is polled every few seconds by the platform, so it needs
  // its own ceiling rather than the shared one.
  @Throttle({ default: { ttl: 60_000, limit: 600 } })
  async check(@Res() response: Response): Promise<void> {
    try {
      await this.prisma.$queryRaw`SELECT 1`;
      response.status(HttpStatus.OK).json({ status: 'ok' });
    } catch {
      response
        .status(HttpStatus.SERVICE_UNAVAILABLE)
        .json({ status: 'unavailable' });
    }
  }
}
