import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Observable, map } from 'rxjs';
import { serializeBigInt } from '../money';

/**
 * Converts every BigInt in a response to a number on the way out.
 *
 * Money is held as `bigint` all the way from Postgres through Prisma, and
 * `JSON.stringify` throws on one rather than guessing what to do. Doing it
 * here, once, means no DTO or controller has to remember — and no money
 * field can be silently dropped from a response because someone forgot.
 */
@Injectable()
export class BigIntInterceptor implements NestInterceptor {
  intercept(
    _context: ExecutionContext,
    next: CallHandler,
  ): Observable<unknown> {
    return next.handle().pipe(map((payload) => serializeBigInt(payload)));
  }
}
