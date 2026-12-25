import { SetMetadata } from '@nestjs/common';

export const IS_PUBLIC_KEY = 'fynx:isPublic';

/**
 * Opens a route to unauthenticated callers.
 *
 * Only sign-up, sign-in, token refresh, password reset and verification
 * carry this. Everything else is protected by the global guard, and deleting
 * a `@Public()` is always safe while adding one needs a reason.
 */
export const Public = () => SetMetadata(IS_PUBLIC_KEY, true);
