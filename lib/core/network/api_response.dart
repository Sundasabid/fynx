import '../error/failures.dart';

/// The one shape every response from the API has (CLAUDE.md §5 and
/// never-ignore rule 10).
///
/// ```json
/// {
///   "success": true,
///   "message": "Transaction retrieved successfully",
///   "data": { "id": "550e8400-…", "amountMinor": 125000 },
///   "errors": null
/// }
/// ```
///
/// Every response is read through [parse], so no repository picks `success`,
/// `message` or `errors` out of a map by hand and no two of them disagree
/// about what a response looks like.
///
/// [message] is **not** shown to anyone. Server text names tables, columns
/// and constraints; it belongs in [Failure.debugDetail] and a log, and the
/// text a user reads comes from the app's own `Failure` classes
/// (never-ignore rule 11).
class ApiResponse<T> {
  const ApiResponse({
    required this.success,
    required this.data,
    this.message,
    this.errors,
  });

  final bool success;
  final T? data;

  /// Developer-facing. Never render this.
  final String? message;

  /// Field name to messages, on a validation failure. Null otherwise.
  final Map<String, List<String>>? errors;

  /// Reads a decoded JSON body, turning `data` into [T] with [fromData].
  ///
  /// Throws a [Failure] rather than returning a half-read response, because
  /// every caller is already inside `HttpErrorMapper.guard`, which turns a
  /// thrown Failure into an `Err` unchanged. A body the app cannot read at
  /// all is a [ServerFailure]: the request may well have succeeded, but the
  /// app has no idea what happened, and saying so is better than showing a
  /// screen built from guesses.
  static ApiResponse<T> parse<T>(
    Object? body,
    T Function(Object? data) fromData,
  ) {
    if (body is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'response body was ${body.runtimeType}, not an object',
      );
    }

    final success = body['success'];
    if (success is! bool) {
      throw ServerFailure(
        debugDetail: "response had no boolean 'success' field",
      );
    }

    return ApiResponse<T>(
      success: success,
      // `data` is null on a failure, and for an endpoint that returns
      // nothing. fromData is only called when there is something to read.
      data: body['data'] == null ? null : fromData(body['data']),
      message: body['message'] as String?,
      errors: _fieldErrors(body['errors']),
    );
  }

  /// The payload, or a [ServerFailure] when an endpoint that must return one
  /// did not.
  ///
  /// For the endpoints that return no body, read [success] instead.
  T get requireData {
    final value = data;
    if (value == null) {
      throw ServerFailure(
        debugDetail: 'response succeeded with no data: $message',
      );
    }
    return value;
  }

  /// Reads `{"email": ["Email is required."]}`.
  ///
  /// A server that sends a bare string, or a single message instead of a
  /// list, still produces usable field errors — this runs on a failure path,
  /// where throwing again would replace a precise message with a vague one.
  static Map<String, List<String>>? _fieldErrors(Object? raw) {
    if (raw is! Map) return null;

    final out = <String, List<String>>{};
    raw.forEach((key, value) {
      if (key is! String) return;
      out[key] = switch (value) {
        String() => [value],
        Iterable() => value.whereType<Object>().map((m) => '$m').toList(),
        null => const [],
        _ => ['$value'],
      };
    });
    return out.isEmpty ? null : out;
  }
}
