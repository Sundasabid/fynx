import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../config/constants/app_constants.dart';
import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/network/api_response.dart';

/// Turns a backend error into a [Failure], in exactly one place.
///
/// This file is the only thing in the app that knows what a `DioException`
/// is. Blocs, use cases and widgets see a [Failure] and nothing else, which
/// is what keeps the backend a `lib/data/` concern.
///
/// The status-code table from BACKEND_CONTRACT.md §1.2 is written once, in
/// [fromStatus], as CLAUDE.md §5 asks. It briefly lived in a second file so
/// the old Supabase client could share it; that client is gone and so is the
/// file.
///
/// Server text never becomes [Failure.userMessage]. A 500's body says which
/// constraint failed on which table; the user gets the app's own wording and
/// the original goes to [Failure.debugDetail] for the log and the crash
/// report (CLAUDE.md never-ignore rule 11).
abstract final class DioErrorMapper {
  /// Maps any thrown object to a [Failure].
  static Failure map(Object error) {
    if (error is DioException) return _dio(error);
    return fromTransport(error);
  }

  /// Maps a non-2xx status code.
  ///
  /// [fieldErrors] comes from the response envelope's `errors` object, so a
  /// form can show each message under the right input.
  static Failure fromStatus(
    int statusCode, {
    String? debugDetail,
    Map<String, List<String>> fieldErrors = const {},
  }) {
    final detail = debugDetail == null
        ? 'HTTP $statusCode'
        : 'HTTP $statusCode: $debugDetail';

    return switch (statusCode) {
      400 || 422 => ValidationFailure(
        fieldErrors: fieldErrors,
        debugDetail: detail,
      ),
      401 => UnauthorizedFailure(debugDetail: detail),
      403 => UnauthorizedFailure(
        message: "You don't have permission to do that.",
        debugDetail: detail,
      ),
      404 => NotFoundFailure(debugDetail: detail),
      409 => ConflictFailure(debugDetail: detail),
      429 => RateLimitedFailure(debugDetail: detail),
      >= 500 => ServerFailure(debugDetail: detail),
      _ => UnknownFailure(debugDetail: detail),
    };
  }

  /// Maps an error thrown before any status code exists.
  static Failure fromTransport(Object error) {
    if (error is Failure) return error;
    if (error is TimeoutException) {
      return TimeoutFailure(debugDetail: error.toString());
    }
    if (error is SocketException || error is HttpException) {
      return NetworkFailure(debugDetail: error.toString());
    }
    if (error is FormatException) {
      // The request worked; the app could not read the answer.
      return ServerFailure(debugDetail: error.toString());
    }
    return UnknownFailure(debugDetail: error.toString());
  }

  /// Runs [body] and converts a throw into an [Err].
  ///
  /// Every call is bounded by [timeout] as a backstop behind dio's own
  /// per-stage timeouts, so a request that somehow answers neither way
  /// becomes a [TimeoutFailure] instead of leaving a screen loading for good.
  static Future<Result<T>> guard<T>(
    Future<T> Function() body, {
    Duration? timeout = AppConstants.networkTimeout,
  }) async {
    try {
      final call = body();
      return Ok(timeout == null ? await call : await call.timeout(timeout));
    } catch (error) {
      return Err(map(error));
    }
  }

  static Failure _dio(DioException e) {
    final detail = _detail(e);

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return TimeoutFailure(debugDetail: detail);

      case DioExceptionType.connectionError:
        return NetworkFailure(debugDetail: detail);

      case DioExceptionType.cancel:
        // The screen was closed mid-request. Nothing went wrong and nobody
        // is left to be told, but a Result still has to come back.
        return RequestCancelledFailure(debugDetail: detail);

      case DioExceptionType.badCertificate:
        // Not a network blip: something is between the app and the server.
        return NetworkFailure(debugDetail: 'bad certificate: $detail');

      case DioExceptionType.badResponse:
        return _status(e, detail);

      case DioExceptionType.unknown:
        // dio wraps the underlying error here, so check it before giving up.
        final inner = e.error;
        if (inner != null && inner is! DioException) {
          return fromTransport(inner);
        }
        return UnknownFailure(debugDetail: detail);
    }
  }

  /// A status the server actually sent.
  ///
  /// Two bodies are read before handing over to the shared table: the field
  /// errors a form needs, and the one 403 the login screen must tell apart.
  static Failure _status(DioException e, String detail) {
    final status = e.response?.statusCode ?? 0;
    final body = e.response?.data;

    if (status == 403) {
      final verified = _emailNotVerified(body, detail);
      if (verified != null) return verified;
    }

    return fromStatus(
      status,
      debugDetail: detail,
      fieldErrors: status == 400 || status == 422
          ? _fieldErrors(body)
          : const {},
    );
  }

  /// The `errors` object from a 400 or 422, so the form screens can show
  /// each message under the right input (CLAUDE.md §5).
  static Map<String, List<String>> _fieldErrors(Object? body) {
    try {
      return ApiResponse.parse<void>(body, (_) {}).errors ?? const {};
    } catch (_) {
      // A validation response the app cannot read is still a validation
      // response. Show the generic wording rather than a server error.
      return const {};
    }
  }

  /// A 403 is "signed in, but not allowed" — except for the one case the
  /// login screen needs to tell apart, where the account exists and its
  /// address has not been confirmed (BACKEND_CONTRACT.md §1.7).
  static Failure? _emailNotVerified(Object? body, String detail) {
    if (body is! Map || body['code'] != 'email_not_verified') return null;

    final data = body['data'];
    return EmailNotVerifiedFailure(
      email: data is Map ? '${data['email'] ?? ''}' : '',
      debugDetail: detail,
    );
  }

  /// What goes in the log: the method, the path, the status, and the
  /// server's own message if it sent one.
  ///
  /// Never the request body — it holds passwords on the auth routes and the
  /// user's own figures everywhere else (CLAUDE.md §4).
  static String _detail(DioException e) {
    final method = e.requestOptions.method;
    final path = e.requestOptions.path;
    final status = e.response?.statusCode;
    final body = e.response?.data;
    final serverMessage = body is Map ? body['message'] : null;

    return [
      '$method $path',
      if (status != null) 'HTTP $status',
      if (serverMessage != null) '$serverMessage',
      if (status == null && e.message != null) '${e.message}',
    ].join(' — ');
  }
}
