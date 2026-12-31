import { HttpStatus } from '@nestjs/common';
import { HealthController } from './health.controller';
import type { PrismaService } from '../prisma/prisma.service';

/**
 * The check a host polls before it routes traffic to a container. It has to
 * be honest in both directions: a green check in front of an unreachable
 * database sends every request to a 500, and a red one in front of a healthy
 * server takes the deployment down.
 */
describe('HealthController', () => {
  function capture() {
    let status = 0;
    let body: unknown;

    return {
      response: {
        status(code: number) {
          status = code;
          return this;
        },
        json(payload: unknown) {
          body = payload;
        },
      },
      read: () => ({ status, body }),
    };
  }

  it('is ok when the database answers', async () => {
    const prisma = {
      $queryRaw: jest.fn().mockResolvedValue([{ '?column?': 1 }]),
    };
    const capture_ = capture();

    await new HealthController(prisma as unknown as PrismaService).check(
      capture_.response as never,
    );

    expect(capture_.read()).toEqual({
      status: HttpStatus.OK,
      body: { status: 'ok' },
    });
  });

  it('is unavailable when the database does not', async () => {
    const prisma = {
      $queryRaw: jest.fn().mockRejectedValue(new Error('down')),
    };
    const capture_ = capture();

    await new HealthController(prisma as unknown as PrismaService).check(
      capture_.response as never,
    );

    expect(capture_.read()).toEqual({
      status: HttpStatus.SERVICE_UNAVAILABLE,
      body: { status: 'unavailable' },
    });
  });

  it('says nothing about why', async () => {
    const prisma = {
      $queryRaw: jest
        .fn()
        .mockRejectedValue(new Error('connect ECONNREFUSED 10.0.0.4:5432')),
    };
    const capture_ = capture();

    await new HealthController(prisma as unknown as PrismaService).check(
      capture_.response as never,
    );

    expect(JSON.stringify(capture_.read().body)).not.toContain('10.0.0.4');
  });
});
