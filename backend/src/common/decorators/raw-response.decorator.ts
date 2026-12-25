import { SetMetadata } from '@nestjs/common';

export const RAW_RESPONSE_KEY = 'fynx:rawResponse';

/**
 * Marks a handler whose return value ships as-is, without the API envelope.
 *
 * Only the two pages opened from an email use it: everything the app talks to
 * goes through `ApiResponse<T>`, and that is a rule worth keeping expensive
 * to break. A handler that returns HTML has nowhere to put `success` and
 * `errors`, and a browser has nothing to do with them.
 */
export const RawResponse = (): MethodDecorator =>
  SetMetadata(RAW_RESPONSE_KEY, true);
