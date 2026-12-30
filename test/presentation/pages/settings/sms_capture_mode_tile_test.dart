// Audit reference: AUDIT_REPORT.md — M14.
//
// The choice between holding a captured transaction for approval and logging
// it straight away. It did not exist: capture always logged at once.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/presentation/pages/settings/widgets/sms_capture_mode_tile.dart';

import '../../../support/pump_screen.dart';

void main() {
  Future<SmsCaptureMode?> pumpTile(
    WidgetTester tester, {
    required SmsCaptureMode mode,
    double textScale = 1.0,
    Size size = phone,
  }) async {
    SmsCaptureMode? chosen;
    await pumpScreen(
      tester,
      // In a scroll view, as it is on the Settings screen: at a large system
      // font two descriptions are taller than a small phone, and the answer
      // to that is to scroll, not to cut the explanation short.
      Scaffold(
        body: ListView(
          children: [
            SmsCaptureModeTile(
              mode: mode,
              onChanged: (value) => chosen = value,
            ),
          ],
        ),
      ),
      textScale: textScale,
      size: size,
    );
    await tester.pump();
    return chosen;
  }

  testWidgets('offers both answers and says what each one does', (
    tester,
  ) async {
    await pumpTile(tester, mode: SmsCaptureMode.askFirst);

    expect(find.text('Ask me first'), findsOneWidget);
    expect(find.text('Log it straight away'), findsOneWidget);
    // The consequence, not just the name: one of these changes a balance
    // without being asked.
    expect(
      find.textContaining('does not change until you approve'),
      findsOneWidget,
    );
  });

  testWidgets('shows which one is chosen', (tester) async {
    await pumpTile(tester, mode: SmsCaptureMode.autoAdd);

    final chosen = find.ancestor(
      of: find.text('Log it straight away'),
      matching: find.byType(Semantics),
    );
    expect(
      tester
          .getSemantics(chosen.first)
          .flagsCollection
          .isInMutuallyExclusiveGroup,
      isTrue,
    );
  });

  testWidgets('tapping the other answer reports it', (tester) async {
    SmsCaptureMode? chosen;
    await pumpScreen(
      tester,
      Scaffold(
        body: ListView(
          children: [
            SmsCaptureModeTile(
              mode: SmsCaptureMode.askFirst,
              onChanged: (value) => chosen = value,
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Log it straight away'));
    await tester.pump();

    expect(chosen, SmsCaptureMode.autoAdd);
  });

  testWidgets('each answer is tall enough to tap', (tester) async {
    await pumpTile(tester, mode: SmsCaptureMode.askFirst);

    for (final label in ['Ask me first', 'Log it straight away']) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(row.first).height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('fits a small phone at twice the font size', (tester) async {
    await pumpTile(
      tester,
      mode: SmsCaptureMode.askFirst,
      textScale: 2.0,
      size: smallPhone,
    );

    expectNoOverflow(tester);
  });
}
