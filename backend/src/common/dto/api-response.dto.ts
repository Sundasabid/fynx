/**
 * The one response shape, from CLAUDE.md section 5 and BACKEND_CONTRACT.md
 * section 1.1. Every response the API sends is this, success or failure —
 * the Flutter app parses every call through a single `ApiResponse<T>` and
 * has no second path for a differently shaped body.
 */
export interface ApiResponse<T> {
  success: boolean;
  message: string;
  data: T | null;
  /**
   * Field name to messages, for a form to show each under the right input.
   * The keys must match the request body's field names.
   */
  errors: Record<string, string[]> | null;
  /**
   * A machine-readable reason, on the few failures where the app does more
   * than show the message — today only `email_not_verified`, which the login
   * screen turns into its "resend the link" state
   * (BACKEND_CONTRACT.md section 1.7).
   *
   * Optional, and left out of every other body, so the shape every other
   * response sends is unchanged.
   */
  code?: string;
}

export function ok<T>(data: T, message = 'OK'): ApiResponse<T> {
  return { success: true, message, data, errors: null };
}

export function fail(
  message: string,
  errors: Record<string, string[]> | null = null,
  code?: string,
  data: unknown = null,
): ApiResponse<never> {
  const body: ApiResponse<never> = {
    success: false,
    message,
    data: data as never,
    errors,
  };

  // Added only when there is one: an explicit `code: undefined` would be
  // serialised away anyway, but leaving the key off keeps the body the app's
  // tests compare against byte for byte.
  if (code) body.code = code;

  return body;
}
