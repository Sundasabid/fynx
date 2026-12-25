import {
  ExecutionContext,
  InternalServerErrorException,
  createParamDecorator,
} from '@nestjs/common';
import { Request } from 'express';

/** What the access token carries, once verified. */
export interface AuthenticatedUser {
  id: string;
  email: string;
  tokenVersion: number;
}

/**
 * The signed-in user's id, taken from the verified token and nowhere else.
 *
 * This decorator is the only way a service learns whose data it is working
 * with. A user id in a body, a path or a header is a claim, not a fact — the
 * old Supabase function took a uid from the request body and trusted it
 * (audit H1), and this is what stops that pattern from coming back.
 */
export const CurrentUser = createParamDecorator(
  (field: keyof AuthenticatedUser | undefined, ctx: ExecutionContext) => {
    const request = ctx.switchToHttp().getRequest<Request>();
    const user = (request as Request & { user?: AuthenticatedUser }).user;

    if (!user) {
      // Reaching a handler without a user means the guard was left off the
      // route. Fail loudly rather than quietly operating on nobody's data.
      throw new InternalServerErrorException(
        'Route is missing its authentication guard',
      );
    }

    return field ? user[field] : user;
  },
);
