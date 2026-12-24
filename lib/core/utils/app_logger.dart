import 'package:flutter/foundation.dart';

/// The app's only logging entry point.
///
/// Two rules, both from CLAUDE.md section 4 (audit L9):
///
/// 1. **Nothing is logged in release.** Every method compiles down to a
///    no-op behind `kDebugMode`, so a release build cannot write to logcat
///    or the device console at all.
/// 2. **Never log personal or financial data.** Not SMS bodies, not AI
///    request or response text, not amounts, merchants, emails or tokens.
///    Log what happened and where, not what it was about. When a value
///    really is needed to debug something, log its shape — a length, a
///    type, a count — with [describe].
///
/// `debugPrint` is deliberately not used anywhere else in `lib/`.
abstract final class AppLogger {
  /// Something ordinary worth seeing while developing.
  ///
  /// [area] is a short tag such as 'auth' or 'sms'.
  static void debug(String area, String message) {
    if (!kDebugMode) return;
    debugPrint('[$area] $message');
  }

  /// Something went wrong. [error] is printed only in debug builds; in
  /// release, report it through `ErrorReporting.recordError` instead, which
  /// scrubs it before it reaches Sentry.
  static void error(String area, String message, [Object? error]) {
    if (!kDebugMode) return;
    debugPrint('[$area] ERROR $message${error == null ? '' : ': $error'}');
  }

  /// Describes a value without revealing it: its type and size only.
  ///
  /// Use this instead of interpolating the value itself.
  ///
  /// ```dart
  /// AppLogger.debug('sms', 'parsing ${AppLogger.describe(body)}');
  /// // [sms] parsing String(len 143)
  /// ```
  static String describe(Object? value) => switch (value) {
    null => 'null',
    final String s => 'String(len ${s.length})',
    final Iterable<Object?> i => '${value.runtimeType}(n ${i.length})',
    final Map<Object?, Object?> m => 'Map(n ${m.length})',
    final num _ => 'num',
    _ => value.runtimeType.toString(),
  };
}
