// lib/core/error/error_reporting.dart
//
// Fynx's single crash-handling entry point (audit C3). Before this existed
// there were no global handlers at all: an uncaught error in a release
// build produced a blank screen and nothing ever reached us.
//
// Three things are installed here, all through [ErrorReporting.bootstrap]:
//
//   1. `runZonedGuarded`                      — uncaught async errors
//   2. `FlutterError.onError`                 — errors inside the framework
//      `PlatformDispatcher.instance.onError`  — uncaught platform/engine errors
//   3. `ErrorWidget.builder`                  — what a broken widget renders
//
// Crash reporting is Sentry. The DSN is NOT committed and NOT read from the
// bundled .env
// (that file ships inside the APK) — it comes from the build command:
//
//   flutter build appbundle --release --dart-define=SENTRY_DSN=https://...
//
// With no DSN the app still runs and still handles errors locally; it just
// doesn't upload them. See RELEASE.md.
//
// ---------------------------------------------------------------------------
// Privacy
// ---------------------------------------------------------------------------
// Fynx handles bank SMS bodies, transaction amounts and email addresses.
// None of that may leave the device. The defence is deliberately layered,
// because an exception *message* can contain anything:
//
//   * `sendDefaultPii = false`  — no IP address, no device name, no user id.
//   * `event.user` is cleared outright in `beforeSend`.
//   * Breadcrumbs are dropped entirely (`beforeBreadcrumb` returns null).
//     This matters more than it looks: Sentry records `print`/`debugPrint`
//     as breadcrumbs, and this app debugPrints raw SMS bodies and raw AI
//     responses (audit L9). Dropping them is the only way to be sure.
//   * Every message and exception string is run through [ErrorScrubber],
//     which redacts emails, currency amounts and long digit runs.
//   * Reports are sent from release builds only, so debug sessions can
//     never upload a developer's own test data.
//
// Scrubbing text is best-effort by nature; the first four measures are the
// ones that actually bound the blast radius.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import '../config/app_flavor.dart';
import '../utils/app_logger.dart';
import '../../config/themes/app_colors.dart';

/// Redacts the categories of user data Fynx must never upload.
///
/// Pure and side-effect free so it can be unit tested directly — see
/// `test/core/error/error_reporting_test.dart`.
@visibleForTesting
class ErrorScrubber {
  ErrorScrubber._();

  /// Hard cap on any single uploaded string. A runaway message (a whole SMS
  /// inbox, a full Gemini response) is truncated rather than sent.
  static const int maxLength = 500;

  static const String emailPlaceholder = '[redacted-email]';
  static const String amountPlaceholder = '[redacted-amount]';
  static const String numberPlaceholder = '[redacted-number]';

  static final RegExp _email = RegExp(
    r"[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+",
  );

  /// `PKR 7,000.00`, `Rs.1020`, `Rs 1,020`, `$12.34`, `USD 500`.
  static final RegExp _currencyAmount = RegExp(
    r'(?:PKR|RS\.?|USD|\$)\s*[\d,]+(?:\.\d{1,2})?',
    caseSensitive: false,
  );

  /// Any bare run of 4+ digits (optionally separated/decimal). Catches
  /// amounts written without a currency marker, plus ids and timestamps.
  /// Deliberately does not touch 1–3 digit numbers so error codes, HTTP
  /// statuses and counts stay readable.
  static final RegExp _longNumber = RegExp(
    r'(?<![\w.])\d[\d,]{3,}(?:\.\d+)?(?![\w.])',
  );

  /// Returns [input] with emails, amounts and long numbers replaced, and
  /// truncated to [maxLength].
  static String scrub(String input) {
    if (input.isEmpty) return input;

    final redacted = input
        .replaceAll(_email, emailPlaceholder)
        .replaceAll(_currencyAmount, amountPlaceholder)
        .replaceAll(_longNumber, numberPlaceholder);

    if (redacted.length <= maxLength) return redacted;
    return '${redacted.substring(0, maxLength)}…[truncated]';
  }

  /// Applies [scrub] to every free-text field on [event] and strips the
  /// fields that carry identity or history. Exposed for testing; wired up as
  /// Sentry's `beforeSend`.
  static SentryEvent scrubEvent(SentryEvent event) {
    event.user = null;
    event.request = null;
    event.breadcrumbs = const [];
    event.serverName = null;

    final message = event.message;
    if (message != null) {
      message.formatted = scrub(message.formatted);
      if (message.template != null) {
        message.template = scrub(message.template!);
      }
      message.params = null;
    }

    final exceptions = event.exceptions;
    if (exceptions != null) {
      for (final exception in exceptions) {
        final value = exception.value;
        if (value != null) exception.value = scrub(value);
      }
    }

    return event;
  }
}

/// Global error handling and crash reporting.
class ErrorReporting {
  ErrorReporting._();

  /// Injected at build time with `--dart-define=SENTRY_DSN=...`. Empty by
  /// default, which disables uploading.
  static const String _dsn = String.fromEnvironment('SENTRY_DSN');

  /// Overridable in tests so the handler wiring can be exercised without a
  /// real Sentry client.
  @visibleForTesting
  static bool debugForceReportingDisabled = false;

  /// True only when a DSN was supplied *and* this is a release build.
  static bool get isReportingEnabled =>
      _dsn.isNotEmpty && kReleaseMode && !debugForceReportingDisabled;

  /// Runs [appRunner] with every global error handler installed.
  ///
  /// Everything — binding initialisation, Sentry init and the app itself —
  /// happens inside one guarded zone, so an error thrown during startup is
  /// caught by the same handler as one thrown ten minutes in.
  static Future<void> bootstrap(Future<void> Function() appRunner) async {
    await runZonedGuarded(() async {
      WidgetsFlutterBinding.ensureInitialized();

      installErrorWidgetBuilder();

      if (isReportingEnabled) {
        await SentryFlutter.init(_configureSentry);
      }

      // After Sentry's init, which installs handlers of its own — ours must
      // win so that scrubbing and the debug-mode behaviour below apply.
      installHandlers();

      await appRunner();
    }, recordError);
  }

  /// Installs `FlutterError.onError` and `PlatformDispatcher.onError`.
  @visibleForTesting
  static void installHandlers() {
    FlutterError.onError = (details) {
      // Keep the familiar console output in debug; it is how you actually
      // diagnose a layout/build error while developing.
      if (kDebugMode) FlutterError.presentError(details);
      recordError(
        details.exception,
        details.stack ?? StackTrace.current,
        context: details.context?.toString(),
      );
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      recordError(error, stack, context: 'PlatformDispatcher');
      // true = handled; returning false re-raises and kills the isolate.
      return true;
    };
  }

  /// Replaces the default red/grey error box.
  ///
  /// Debug keeps Flutter's own screen (it names the file and line). Release
  /// shows something a user can act on instead of a blank grey rectangle.
  @visibleForTesting
  static void installErrorWidgetBuilder() {
    ErrorWidget.builder = (details) {
      if (kDebugMode) return ErrorWidget(details.exception);
      return const _FriendlyErrorView();
    };
  }

  /// Single funnel for every captured error. Safe to call before Sentry is
  /// initialised and safe to call when it is disabled.
  static void recordError(Object error, StackTrace stack, {String? context}) {
    AppLogger.error('crash', context ?? 'uncaught', error);
    if (kDebugMode) debugPrintStack(stackTrace: stack);

    if (!isReportingEnabled) return;

    // Never let the reporter itself crash the app.
    unawaited(
      Sentry.captureException(
        error,
        stackTrace: stack,
      ).catchError((Object _) => SentryId.empty()),
    );
  }

  static void _configureSentry(SentryFlutterOptions options) {
    options.dsn = _dsn;
    // The build's own environment, not a constant. This said `production`
    // for every build, so a crash from a tester's staging app arrived in the
    // same feed as one in front of real users, with nothing to tell them
    // apart (audit M11).
    options.environment = Flavor.sentryEnvironment;

    // --- privacy -----------------------------------------------------
    options.sendDefaultPii = false;
    options.attachScreenshot = false;
    options.attachViewHierarchy = false;
    options.beforeSend = (event, hint) => ErrorScrubber.scrubEvent(event);
    // Drops console/navigation/HTTP breadcrumbs wholesale — see the file
    // header for why this is not merely belt-and-braces here.
    options.beforeBreadcrumb = (breadcrumb, hint) => null;

    // --- volume ------------------------------------------------------
    // Crashes only. No performance tracing, no profiling: this is a
    // mobile-data-sensitive app and tracing is not what C3 is about.
    options.tracesSampleRate = 0.0;
    options.enableAutoSessionTracking = false;
  }
}

/// Release-mode replacement for Flutter's error box.
class _FriendlyErrorView extends StatelessWidget {
  const _FriendlyErrorView();

  @override
  Widget build(BuildContext context) {
    // No Theme.of here: this widget is rendered precisely when something
    // upstream has already failed, and an inherited-widget lookup is one
    // more thing that can throw.
    return const Material(
      color: AppColors.darkBg,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: Colors.white70,
              ),
              SizedBox(height: 12),
              Text(
                "Something went wrong here.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Please go back and try again.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
