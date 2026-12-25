import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Observable, map } from 'rxjs';
import { ApiResponse, ok } from '../dto/api-response.dto';

/**
 * Wraps every successful handler's return value in the response envelope, so
 * no controller has to remember to do it and none of them can disagree about
 * the shape.
 *
 * A handler returns its payload; if it wants to set the envelope's `message`
 * it returns `{ data, message }` instead, which this unwraps.
 */
@Injectable()
export class ResponseInterceptor<T>
  implements NestInterceptor<T, ApiResponse<unknown>>
{
  intercept(
    _context: ExecutionContext,
    next: CallHandler<T>,
  ): Observable<ApiResponse<unknown>> {
    return next.handle().pipe(
      map((payload) => {
        if (isEnveloped(payload)) return payload;
        if (isMessaged(payload)) return ok(payload.data, payload.message);
        return ok(payload ?? null);
      }),
    );
  }
}

function isEnveloped(value: unknown): value is ApiResponse<unknown> {
  return (
    typeof value === 'object' &&
    value !== null &&
    'success' in value &&
    'data' in value &&
    'errors' in value
  );
}

function isMessaged(
  value: unknown,
): value is { data: unknown; message: string } {
  return (
    typeof value === 'object' &&
    value !== null &&
    'message' in value &&
    'data' in value &&
    typeof (value as { message: unknown }).message === 'string'
  );
}
