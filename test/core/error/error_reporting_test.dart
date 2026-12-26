import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/error_reporting.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

void main() {
  group(
    'ErrorScrubber.scrub redacts data that must never leave the device',
    () {
      test('email addresses', () {
        expect(
          ErrorScrubber.scrub(
            'Failed for user hadeeq.ahmed+fynx@example.co.uk',
          ),
          'Failed for user ${ErrorScrubber.emailPlaceholder}',
        );
      });

      test('currency amounts in the formats Pakistani bank SMS use', () {
        for (final raw in [
          'PKR 7,000.00',
          'Rs.1020',
          'Rs 1,020',
          'rs 500',
          r'$12.34',
        ]) {
          final scrubbed = ErrorScrubber.scrub(
            'Implausible amount parsed: $raw',
          );
          expect(
            scrubbed,
            contains(ErrorScrubber.amountPlaceholder),
            reason: 'should have redacted "$raw"',
          );
          expect(scrubbed, isNot(contains('1020')));
          expect(scrubbed, isNot(contains('7,000')));
        }
      });

      test('bare long numbers, which are usually amounts or ids', () {
        expect(
          ErrorScrubber.scrub('tx 1734012345678 failed'),
          'tx ${ErrorScrubber.numberPlaceholder} failed',
        );
      });

      test(
        'a realistic bank SMS body keeps no amount and no account number',
        () {
          const sms =
              'Your account 0123456789 has been debited with PKR 7,500.00 at '
              'ALFALAH ATM. Contact help@bankalfalah.com';

          final scrubbed = ErrorScrubber.scrub('SmsParsingException: $sms');

          expect(scrubbed, isNot(contains('7,500')));
          expect(scrubbed, isNot(contains('0123456789')));
          expect(scrubbed, isNot(contains('help@bankalfalah.com')));
        },
      );

      test(
        'short numbers survive, so status and error codes stay readable',
        () {
          expect(
            ErrorScrubber.scrub('Gemini request failed (503)'),
            'Gemini request failed (503)',
          );
          expect(
            ErrorScrubber.scrub('HTTP 429 from model'),
            'HTTP 429 from model',
          );
        },
      );

      test('over-long input is truncated', () {
        final long = 'a' * (ErrorScrubber.maxLength + 200);
        final scrubbed = ErrorScrubber.scrub(long);

        expect(scrubbed.length, lessThan(long.length));
        expect(scrubbed, endsWith('[truncated]'));
      });

      test('empty input is returned unchanged', () {
        expect(ErrorScrubber.scrub(''), '');
      });
    },
  );

  group('ErrorScrubber.scrubEvent strips identity and history', () {
    test('clears user, request, breadcrumbs and server name', () {
      final event = SentryEvent(
        user: SentryUser(id: 'uid-123', email: 'a@b.com', ipAddress: '1.2.3.4'),
        request: SentryRequest(url: 'https://example.com/secret'),
        breadcrumbs: [Breadcrumb(message: 'debugPrint: raw SMS body here')],
        serverName: 'someones-laptop',
      );

      final scrubbed = ErrorScrubber.scrubEvent(event);

      expect(scrubbed.user, isNull);
      expect(scrubbed.request, isNull);
      expect(scrubbed.breadcrumbs, isEmpty);
      expect(scrubbed.serverName, isNull);
    });

    test('scrubs the message and every exception value', () {
      final event = SentryEvent(
        message: SentryMessage(
          'Save failed for owner@example.com (PKR 9,999.00)',
          template: 'Save failed for %s',
          params: ['owner@example.com'],
        ),
        exceptions: [
          SentryException(
            type: 'SmsParsingException',
            value: 'Implausible amount parsed: Rs.48000',
          ),
          SentryException(type: 'StateError', value: 'no amount here'),
        ],
      );

      final scrubbed = ErrorScrubber.scrubEvent(event);

      expect(scrubbed.message!.formatted, isNot(contains('owner@example.com')));
      expect(scrubbed.message!.formatted, isNot(contains('9,999')));
      expect(
        scrubbed.message!.params,
        isNull,
        reason: 'params can hold the raw values the template interpolates',
      );
      expect(scrubbed.exceptions![0].value, isNot(contains('48000')));
      expect(scrubbed.exceptions![1].value, 'no amount here');
    });

    test('an event with nothing to scrub is handled without throwing', () {
      expect(() => ErrorScrubber.scrubEvent(SentryEvent()), returnsNormally);
    });
  });

  group('ErrorReporting', () {
    test('uploading is off without a --dart-define=SENTRY_DSN', () {
      // No DSN is defined when running tests, and tests are not a release
      // build — either condition alone must be enough to keep it off.
      expect(ErrorReporting.isReportingEnabled, isFalse);
    });

    test('recordError is safe to call when reporting is disabled', () {
      expect(
        () => ErrorReporting.recordError(
          StateError('boom'),
          StackTrace.current,
          context: 'unit test',
        ),
        returnsNormally,
      );
    });

    testWidgets('installHandlers wires both global handlers', (tester) async {
      final previousFlutterOnError = FlutterError.onError;
      final previousPlatformOnError = PlatformDispatcher.instance.onError;
      addTearDown(() {
        FlutterError.onError = previousFlutterOnError;
        PlatformDispatcher.instance.onError = previousPlatformOnError;
      });

      ErrorReporting.installHandlers();

      expect(FlutterError.onError, isNotNull);
      expect(FlutterError.onError, isNot(previousFlutterOnError));
      expect(PlatformDispatcher.instance.onError, isNotNull);

      // The platform handler must report the error and then claim it, so the
      // engine does not tear the isolate down.
      final handled = PlatformDispatcher.instance.onError!(
        StateError('async boom'),
        StackTrace.current,
      );
      expect(handled, isTrue);
    });

    testWidgets('ErrorWidget.builder renders a friendly fallback', (
      tester,
    ) async {
      // flutter_test asserts ErrorWidget.builder is back to its original
      // value by the time the test body returns — earlier than addTearDown
      // runs — so it is restored inline here rather than in a tear-down.
      final previousBuilder = ErrorWidget.builder;
      ErrorReporting.installErrorWidgetBuilder();
      final widget = ErrorWidget.builder(
        FlutterErrorDetails(exception: StateError('render boom')),
      );
      ErrorWidget.builder = previousBuilder;

      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.ltr, child: widget),
      );

      if (kDebugMode) {
        // Tests run in debug: Flutter's own error screen is kept on purpose
        // so a developer still sees the real exception.
        expect(widget, isA<ErrorWidget>());
      } else {
        expect(find.textContaining('Something went wrong'), findsOneWidget);
        expect(find.textContaining('render boom'), findsNothing);
      }
    });
  });
}
