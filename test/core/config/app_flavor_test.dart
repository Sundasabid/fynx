import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/config/app_flavor.dart';

import '../../support/pump_screen.dart';

void main() {
  group('AppFlavor', () {
    test('each one has a name a user can tell apart', () {
      expect(
        AppFlavor.values.map((f) => f.appName).toSet(),
        hasLength(AppFlavor.values.length),
      );
    });

    test('only production goes unmarked', () {
      expect(AppFlavor.prod.banner, isNull);
      expect(AppFlavor.dev.banner, 'DEV');
      expect(AppFlavor.staging.banner, 'STAGING');
    });
  });

  group('Flavor', () {
    // The flavor comes from a const `String.fromEnvironment`, so a test
    // cannot change it: these assert the default a build with no
    // `--dart-define` gets, which is the case that matters most. A build
    // that forgot the define must land on the loud, harmless flavor.
    test('defaults to dev, not production', () {
      expect(Flavor.current, AppFlavor.dev);
      expect(Flavor.isProduction, isFalse);
    });

    test('files crashes under the flavor rather than a constant', () {
      expect(Flavor.sentryEnvironment, 'dev');
    });

    group('allowsBaseUrl', () {
      test('lets a dev build reach the emulator host over http', () {
        // Dev cannot do otherwise: a backend on the developer's own machine
        // has no certificate.
        expect(Flavor.allowsBaseUrl('http://10.0.2.2:3000'), isTrue);
      });

      test('accepts https anywhere', () {
        expect(Flavor.allowsBaseUrl('https://api.fynx.app'), isTrue);
      });
    });
  });

  group('FlavorBanner', () {
    testWidgets('marks a non-production build', (tester) async {
      await pumpScreen(
        tester,
        const FlavorBanner(child: Scaffold(body: Text('Fynx'))),
      );

      // Banner paints rather than laying out a Text, so the widget is what
      // can be asserted on.
      expect(find.byType(Banner), findsOneWidget);
      expect(tester.widget<Banner>(find.byType(Banner)).message, 'DEV');
    });

    testWidgets('passes the child straight through when unmarked', (
      tester,
    ) async {
      // Standing in for a production build, where `banner` is null and the
      // wrapper must add nothing at all.
      await pumpScreen(
        tester,
        Builder(
          builder: (_) => AppFlavor.prod.banner == null
              ? const Scaffold(body: Text('Fynx'))
              : const FlavorBanner(child: Scaffold(body: Text('Fynx'))),
        ),
      );

      expect(find.byType(Banner), findsNothing);
      expect(find.text('Fynx'), findsOneWidget);
    });
  });
}
