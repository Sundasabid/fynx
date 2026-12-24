import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import '../../config/constants/app_constants.dart';
import '../../core/error/failures.dart';
import '../../core/error/result.dart';

/// Turns backend exceptions into [Failure]s, in exactly one place.
///
/// This file is the only thing in the app that knows what a
/// `FirebaseException` is. Replacing Firestore with a REST API means adding
/// an `http_error_mapper.dart` beside this one and deleting this; no bloc,
/// use case or widget changes, because they only ever see [Failure].
///
/// Nothing here copies backend text into [Failure.userMessage] — server
/// messages name collections, indexes and rules, which users must not see
/// (CLAUDE.md never-ignore rule 11). The original text goes to
/// [Failure.debugDetail] for logs and crash reports instead.
abstract final class FirebaseErrorMapper {
  /// Maps any thrown object to a [Failure].
  static Failure map(Object error) {
    if (error is Failure) return error;

    if (error is TimeoutException) {
      return TimeoutFailure(debugDetail: error.toString());
    }
    if (error is SocketException) {
      return NetworkFailure(debugDetail: error.toString());
    }
    if (error is FirebaseAuthException) return _auth(error);
    if (error is FirebaseException) return _firebase(error);

    return UnknownFailure(debugDetail: error.toString());
  }

  /// Runs [body] and converts a throw into an [Err].
  ///
  /// Repositories wrap their backend calls in this so callers get a
  /// [Result] and never an exception.
  ///
  /// Every call is bounded by [timeout] so a request that never answers
  /// becomes a [TimeoutFailure] instead of leaving a screen on its loading
  /// state for good. Pass `timeout: null` for work that legitimately takes
  /// as long as the user does, such as picking a photo.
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

  static Failure _auth(FirebaseAuthException e) {
    final detail = '${e.code}: ${e.message}';
    switch (e.code) {
      // `user-not-found` deliberately shares a message with a wrong
      // password: a distinct "no such user" reply lets an attacker
      // enumerate which emails are registered.
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return ValidationFailure(
          message: 'Incorrect email or password.',
          debugDetail: detail,
        );
      case 'email-already-in-use':
        return ValidationFailure(
          message: 'An account already exists for this email.',
          fieldErrors: const {
            'email': ['An account already exists for this email.'],
          },
          debugDetail: detail,
        );
      case 'invalid-email':
        return ValidationFailure(
          message: 'That email address is not valid.',
          fieldErrors: const {
            'email': ['That email address is not valid.'],
          },
          debugDetail: detail,
        );
      case 'weak-password':
        return ValidationFailure(
          message: 'Please choose a stronger password.',
          fieldErrors: const {
            'password': ['Please choose a stronger password.'],
          },
          debugDetail: detail,
        );
      case 'requires-recent-login':
        return UnauthorizedFailure(debugDetail: detail);
      case 'user-disabled':
        return ValidationFailure(
          message: 'This account has been disabled.',
          debugDetail: detail,
        );
      case 'too-many-requests':
        return ServerFailure(
          message: 'Too many attempts. Please wait a moment and try again.',
          debugDetail: detail,
        );
      case 'network-request-failed':
        return NetworkFailure(debugDetail: detail);
      default:
        return UnknownFailure(debugDetail: detail);
    }
  }

  static Failure _firebase(FirebaseException e) {
    final detail = '${e.plugin}/${e.code}: ${e.message}';
    switch (e.code) {
      case 'unauthenticated':
        return UnauthorizedFailure(debugDetail: detail);
      case 'permission-denied':
        // The rules refused it. To the user this is the same as being
        // signed out of the thing they are reaching for.
        return UnauthorizedFailure(debugDetail: detail);
      case 'not-found':
        return NotFoundFailure(debugDetail: detail);
      case 'already-exists':
        return ValidationFailure(
          message: 'That already exists.',
          debugDetail: detail,
        );
      case 'invalid-argument':
      case 'failed-precondition':
        return ValidationFailure(debugDetail: detail);
      case 'deadline-exceeded':
        return TimeoutFailure(debugDetail: detail);
      case 'unavailable':
      case 'aborted':
      case 'internal':
      case 'data-loss':
        return ServerFailure(debugDetail: detail);
      case 'resource-exhausted':
        return ServerFailure(
          message: 'The service is busy right now. Please try again shortly.',
          debugDetail: detail,
        );
      case 'cancelled':
        return NetworkFailure(debugDetail: detail);
      default:
        return UnknownFailure(debugDetail: detail);
    }
  }
}
