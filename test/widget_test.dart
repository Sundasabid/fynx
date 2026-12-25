// This file used to be the `expect(true, isTrue)` placeholder Flutter
// generates, which asserted nothing and made the suite look larger than it
// was (audit H8).
//
// What it holds now is the screen nobody else covers: the one shown when
// the app has no server to talk to. It is the first thing a user would see
// from a misbuilt release, so it has to be a plain explanation rather than
// a crash or a blank window.
//
// Per-screen state tests live beside the screens, under
// test/presentation/pages/, on the harness in test/support/pump_screen.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/network/api_config.dart';
import 'package:penny/main.dart';

void main() {
  testWidgets('a build with no server address says so in plain words', (
    tester,
  ) async {
    await tester.pumpWidget(const InitializationErrorApp());

    expect(find.textContaining("Fynx couldn't start up"), findsOneWidget);
    expect(find.textContaining('server address'), findsOneWidget);

    // Never a stack trace, an exception type or anything about the build
    // (CLAUDE.md never-ignore rule 11).
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.textContaining('dart-define'), findsNothing);
    expect(find.textContaining('FYNX_API_BASE_URL'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the message still fits at the largest system font', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    // A small phone, so the text has the least room it ever gets.
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: const InitializationErrorApp(),
      ),
    );

    expect(find.textContaining("Fynx couldn't start up"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a build without FYNX_API_BASE_URL is not configured', () {
    // The test binary is compiled without the define, which is exactly the
    // case this screen exists for. If this ever reports true, the guard in
    // main() is no longer reachable and the screen above is dead code.
    expect(ApiConfig.isConfigured, isFalse);
  });
}
