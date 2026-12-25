import 'package:equatable/equatable.dart';

/// What went wrong, in terms the app itself understands.
///
/// Nothing above the data layer ever sees a `FirebaseException`, a
/// `SocketException` or a `DioException`: the data layer maps those into one
/// of these (see `lib/data/error/firebase_error_mapper.dart`) and the rest of
/// the app switches on the type. Swapping Firestore for a REST API therefore
/// means writing a new mapper in `lib/data/`, not touching a single bloc or
/// widget.
///
/// [userMessage] is the ONLY text that may be shown to a user. It is short,
/// plain and says what to do next. [debugDetail] carries the original error
/// text for logs and crash reports and must never be rendered.
///
/// A Failure is an [Exception] so that data-layer code can `throw` one inside
/// `FirebaseErrorMapper.guard` and have it come back out as that exact
/// failure (the mapper passes a Failure through untouched). Code above the
/// data layer never throws or catches these — it switches on a [Result].
sealed class Failure extends Equatable implements Exception {
  const Failure({this.debugDetail});

  /// Developer-only context. Never put this on screen.
  final String? debugDetail;

  /// Short, friendly, safe to display.
  String get userMessage;

  @override
  List<Object?> get props => [runtimeType, debugDetail];

  @override
  String toString() => '$runtimeType(${debugDetail ?? userMessage})';
}

/// No usable connection, or the request never reached the server.
final class NetworkFailure extends Failure {
  const NetworkFailure({super.debugDetail});

  @override
  String get userMessage => 'No internet connection. Please try again.';
}

/// The request was sent but took too long.
final class TimeoutFailure extends Failure {
  const TimeoutFailure({super.debugDetail});

  @override
  String get userMessage => 'That took too long. Please try again.';
}

/// Nobody is signed in, the session expired, or the token was rejected.
///
/// A signed-out state is this, never an empty list: see audit M6.
///
/// [message] is overridden for a 403, where the caller is signed in perfectly
/// well and simply may not do that (CLAUDE.md §5).
final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure({
    this.message = 'Please sign in again to continue.',
    super.debugDetail,
  });

  final String message;

  @override
  String get userMessage => message;

  @override
  List<Object?> get props => [...super.props, message];
}

/// Sign-in succeeded but the address has not been confirmed yet.
///
/// Its own type because the login screen reacts to it differently from a
/// wrong password: it offers to resend the verification email. This used to
/// be detected with `e.toString().contains('unverified_email')` (audit H2).
final class EmailNotVerifiedFailure extends Failure {
  const EmailNotVerifiedFailure({required this.email, super.debugDetail});

  final String email;

  @override
  String get userMessage =>
      'Please verify your email address before signing in.';

  @override
  List<Object?> get props => [...super.props, email];
}

/// The input was refused. [fieldErrors] maps a form field name to its
/// messages, so a screen can show each one under the right input.
final class ValidationFailure extends Failure {
  const ValidationFailure({
    this.message = 'Please check the highlighted fields.',
    this.fieldErrors = const {},
    super.debugDetail,
  });

  final String message;
  final Map<String, List<String>> fieldErrors;

  /// The messages for one field, or an empty list when it has none.
  List<String> errorsFor(String field) => fieldErrors[field] ?? const [];

  @override
  String get userMessage => message;

  @override
  List<Object?> get props => [...super.props, message, fieldErrors];
}

/// The thing being read or changed does not exist.
final class NotFoundFailure extends Failure {
  const NotFoundFailure({
    this.message = "We couldn't find that.",
    super.debugDetail,
  });

  final String message;

  @override
  String get userMessage => message;

  @override
  List<Object?> get props => [...super.props, message];
}

/// The record already exists: a duplicate id, or a category name the user
/// already has. A 409.
///
/// Its own type because the fix is different from a validation error: the
/// input was well formed, and the user has to choose a different name or
/// accept that the thing is already there.
final class ConflictFailure extends Failure {
  const ConflictFailure({
    this.message = 'That already exists.',
    super.debugDetail,
  });

  final String message;

  @override
  String get userMessage => message;

  @override
  List<Object?> get props => [...super.props, message];
}

/// Too many requests in too short a time. A 429.
///
/// Separate from [ServerFailure] because nothing is broken and waiting
/// actually works, which is what the message should say.
final class RateLimitedFailure extends Failure {
  const RateLimitedFailure({super.debugDetail});

  @override
  String get userMessage => 'Too many requests. Please wait a moment.';
}

/// The request was cancelled because the screen that asked for it went away
/// (CLAUDE.md §1: cancel requests when the user leaves the screen).
///
/// Nothing went wrong and there is nobody left to tell, but a `Result` still
/// has to come back, so this is the one failure a screen may ignore. It
/// exists as its own type precisely so a screen can tell "you left" apart
/// from "it broke" instead of flashing an error on the way out.
final class RequestCancelledFailure extends Failure {
  const RequestCancelledFailure({super.debugDetail});

  @override
  String get userMessage => 'That request was cancelled.';
}

/// The backend failed: a 5xx, an unavailable service, a quota.
final class ServerFailure extends Failure {
  const ServerFailure({
    this.message = 'Something went wrong on our side. Please try again.',
    super.debugDetail,
  });

  final String message;

  @override
  String get userMessage => message;

  @override
  List<Object?> get props => [...super.props, message];
}

/// Anything that did not match a known case. Always worth reporting.
final class UnknownFailure extends Failure {
  const UnknownFailure({super.debugDetail});

  @override
  String get userMessage => 'Something went wrong. Please try again.';
}
