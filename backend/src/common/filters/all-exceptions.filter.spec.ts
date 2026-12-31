import {
  BadRequestException,
  ForbiddenException,
  HttpStatus,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AllExceptionsFilter } from './all-exceptions.filter';
import type { ApiResponse } from '../dto/api-response.dto';

/**
 * The filter writes every failure the API sends. Two things depend on it
 * exactly: the envelope's shape, which the Flutter app parses through a
 * single `ApiResponse<T>`, and the `code` on the one failure the app acts on
 * rather than merely displays.
 */
describe('AllExceptionsFilter', () => {
  const filter = new AllExceptionsFilter();

  /** Captures what the filter wrote, without a real HTTP layer. */
  function capture(exception: unknown): {
    status: number;
    body: ApiResponse<unknown>;
  } {
    let status = 0;
    let body: ApiResponse<unknown> | undefined;

    const response = {
      status(code: number) {
        status = code;
        return this;
      },
      json(payload: ApiResponse<unknown>) {
        body = payload;
      },
    };

    filter.catch(exception, {
      switchToHttp: () => ({
        getResponse: () => response,
        getRequest: () => ({ method: 'GET', url: '/api/v1/thing' }),
      }),
    } as never);

    return { status, body: body! };
  }

  it('sends the one envelope shape', () => {
    const { status, body } = capture(new NotFoundException('Nothing here'));

    expect(status).toBe(HttpStatus.NOT_FOUND);
    expect(body).toEqual({
      success: false,
      message: 'Nothing here',
      data: null,
      errors: null,
    });
  });

  it('carries a declared code through to the body', () => {
    // The regression this test exists for: the filter kept only the message,
    // so the app read no `code`, and an unverified sign-in showed "you do not
    // have permission" instead of offering to send the link again.
    const { status, body } = capture(
      new ForbiddenException({
        message: 'Email address is not verified',
        code: 'email_not_verified',
        data: { email: 'someone@example.com' },
      }),
    );

    expect(status).toBe(HttpStatus.FORBIDDEN);
    expect(body.code).toBe('email_not_verified');
    expect(body.data).toEqual({ email: 'someone@example.com' });
  });

  it('leaves the code off every failure that does not declare one', () => {
    const { body } = capture(new NotFoundException('Nothing here'));

    expect('code' in body).toBe(false);
  });

  it('keeps field errors keyed by field', () => {
    const { status, body } = capture(
      new BadRequestException({
        message: 'Validation failed',
        errors: { amountMinor: ['Amount must be a whole number of paise.'] },
      }),
    );

    expect(status).toBe(HttpStatus.BAD_REQUEST);
    expect(body.errors).toEqual({
      amountMinor: ['Amount must be a whole number of paise.'],
    });
  });

  it('turns a unique-constraint clash into a conflict', () => {
    const { status, body } = capture(
      new Prisma.PrismaClientKnownRequestError('dup', {
        code: 'P2002',
        clientVersion: '6',
      }),
    );

    expect(status).toBe(HttpStatus.CONFLICT);
    expect(body.success).toBe(false);
  });

  it('never leaks an unexpected error to the caller', () => {
    const { status, body } = capture(new Error('connection string: secret'));

    expect(status).toBe(HttpStatus.INTERNAL_SERVER_ERROR);
    expect(body.message).toBe('Internal server error');
    expect(JSON.stringify(body)).not.toContain('secret');
  });
});
