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
}

export function ok<T>(data: T, message = 'OK'): ApiResponse<T> {
  return { success: true, message, data, errors: null };
}

export function fail(
  message: string,
  errors: Record<string, string[]> | null = null,
): ApiResponse<never> {
  return { success: false, message, data: null, errors };
}
