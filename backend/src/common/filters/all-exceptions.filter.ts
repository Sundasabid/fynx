import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Request, Response } from 'express';
import { ApiResponse, fail } from '../dto/api-response.dto';

/**
 * Turns every thrown thing into the response envelope with the right status
 * code, in one place.
 *
 * Two rules it exists to keep:
 *
 *  1. The status codes stay the small set the app already maps in
 *     `lib/data/error/http_error_mapper.dart`. A code outside that set
 *     becomes an `UnknownFailure` in the app, which shows a generic message.
 *  2. **A server-side message never describes the server.** Table names,
 *     constraint names, query text and stack traces go to the log, not to
 *     the response — the app puts `message` in `Failure.debugDetail`, but a
 *     response body is still something an attacker can read (audit H2,
 *     CLAUDE.md section 9).
 */
@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private readonly logger = new Logger(AllExceptionsFilter.name);

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    const { status, body } = this.describe(exception);

    if (status >= HttpStatus.INTERNAL_SERVER_ERROR) {
      // The only place the real cause is written down.
      this.logger.error(
        `${request.method} ${request.url} failed`,
        exception instanceof Error ? exception.stack : String(exception),
      );
    }

    response.status(status).json(body);
  }

  private describe(exception: unknown): {
    status: number;
    body: ApiResponse<never>;
  } {
    if (exception instanceof HttpException) {
      return {
        status: exception.getStatus(),
        body: fail(
          messageOf(exception),
          fieldErrorsOf(exception),
          codeOf(exception),
          dataOf(exception),
        ),
      };
    }

    if (exception instanceof Prisma.PrismaClientKnownRequestError) {
      return this.describePrisma(exception);
    }

    return {
      status: HttpStatus.INTERNAL_SERVER_ERROR,
      body: fail('Internal server error'),
    };
  }

  /**
   * Only the Prisma codes that mean something to a caller are translated.
   * Everything else is a 500, because a database error the API did not
   * anticipate is the API's fault, not the caller's.
   */
  private describePrisma(error: Prisma.PrismaClientKnownRequestError): {
    status: number;
    body: ApiResponse<never>;
  } {
    switch (error.code) {
      case 'P2002': // unique constraint
        return {
          status: HttpStatus.CONFLICT,
          body: fail('That already exists'),
        };
      case 'P2025': // record not found
        return {
          status: HttpStatus.NOT_FOUND,
          body: fail('Not found'),
        };
      case 'P2003': // foreign key constraint
        return {
          status: HttpStatus.UNPROCESSABLE_ENTITY,
          body: fail('A referenced record does not exist'),
        };
      default:
        this.logger.error(`Unhandled Prisma error ${error.code}`, error.stack);
        return {
          status: HttpStatus.INTERNAL_SERVER_ERROR,
          body: fail('Internal server error'),
        };
    }
  }
}

function messageOf(exception: HttpException): string {
  const response = exception.getResponse();
  if (typeof response === 'string') return response;
  if (typeof response === 'object' && response !== null) {
    const message = (response as { message?: unknown }).message;
    if (typeof message === 'string') return message;
    if (Array.isArray(message)) return 'Validation failed';
  }
  return exception.message;
}

/**
 * The machine-readable reason, when the thrower declared one.
 *
 * Without this the code was dropped on the floor: an unverified sign-in threw
 * `{ message, code: 'email_not_verified' }`, the filter kept only the message,
 * and the app — which reads `body['code']` in
 * `lib/data/error/dio_error_mapper.dart` — saw a plain 403 and showed "You do
 * not have permission" instead of offering to send the link again.
 */
function codeOf(exception: HttpException): string | undefined {
  const response = exception.getResponse();
  if (typeof response !== 'object' || response === null) return undefined;

  const code = (response as { code?: unknown }).code;
  return typeof code === 'string' ? code : undefined;
}

/**
 * Payload a failure needs to carry, which is rare: the unverified sign-in
 * sends back the address, so the resend screen has something to resend to.
 */
function dataOf(exception: HttpException): unknown {
  const response = exception.getResponse();
  if (typeof response !== 'object' || response === null) return null;

  return (response as { data?: unknown }).data ?? null;
}

/**
 * class-validator reports failures as a string array on the exception
 * response. The validation pipe is configured to produce the field map
 * instead; this is the fallback for anything that still arrives as an array.
 */
function fieldErrorsOf(
  exception: HttpException,
): Record<string, string[]> | null {
  const response = exception.getResponse();
  if (typeof response !== 'object' || response === null) return null;

  const errors = (response as { errors?: unknown }).errors;
  if (errors && typeof errors === 'object' && !Array.isArray(errors)) {
    return errors as Record<string, string[]>;
  }

  const message = (response as { message?: unknown }).message;
  if (Array.isArray(message)) {
    return { _: message.map(String) };
  }

  return null;
}
