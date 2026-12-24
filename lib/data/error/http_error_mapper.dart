import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/error/failures.dart';

/// Turns an HTTP response into a [Failure], in exactly one place.
///
/// CLAUDE.md §5 asks for status codes to be mapped once rather than in each
/// caller. Today the only HTTP calls are to this app's Supabase Edge
/// Functions; when the backend becomes a REST API this mapper is the piece
/// that stays, alongside `firebase_error_mapper.dart` until Firestore goes.
///
/// As with every mapper here, server text never becomes [Failure.userMessage]
/// — a backend message names routes, tables and rules. It goes to
/// [Failure.debugDetail] instead (audit H2).
abstract final class HttpErrorMapper {
  /// Maps a non-2xx status code.
  ///
  /// [fieldErrors] comes from the API response's `errors` object, so a form
  /// can show each message under the right input.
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
      409 => ValidationFailure(
        message: 'That already exists.',
        debugDetail: detail,
      ),
      429 => ServerFailure(
        message: 'Too many requests. Please wait a moment and try again.',
        debugDetail: detail,
      ),
      >= 500 => ServerFailure(debugDetail: detail),
      _ => UnknownFailure(debugDetail: detail),
    };
  }

  /// Maps a transport-level error, before any status code exists.
  static Failure fromTransport(Object error) {
    if (error is Failure) return error;
    if (error is TimeoutException) {
      return TimeoutFailure(debugDetail: error.toString());
    }
    if (error is SocketException ||
        error is HttpException ||
        error is http.ClientException) {
      return NetworkFailure(debugDetail: error.toString());
    }
    if (error is FormatException) {
      // A 2xx that is not the JSON we expect is a backend problem.
      return ServerFailure(debugDetail: error.toString());
    }
    return UnknownFailure(debugDetail: error.toString());
  }
}
