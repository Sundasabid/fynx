// The all-tools grid: every tool is offered, and the grid survives a
// large system font (audit H8).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/presentation/pages/quick_actions/quick_actions_page.dart';

import '../../../support/pump_screen.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    await pumpScreen(
      tester,
      const QuickActionsPage(),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
  }

  testWidgets('every tool is offered', (tester) async {
    await pump(tester);

    for (final label in const [
      'Income',
      'Balance',
      'History',
      'Budget',
      'Fynx AI',
      'Debts',
      'Radar',
      'Vault',
    ]) {
      expect(find.text(label), findsOneWidget, reason: '$label is missing');
    }
  });

  testWidgets('the way out is a labelled button', (tester) async {
    await pump(tester);

    expect(find.byTooltip('Close'), findsOneWidget);
  });

  testWidgets('a small phone at a 2x font does not overflow', (tester) async {
    await pump(tester, textScale: 2.0, size: smallPhone);
    expectNoOverflow(tester);
  });

  testWidgets('a tablet is bounded rather than stretched', (tester) async {
    await pump(tester, size: tablet);

    expect(find.text('Income'), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('it reads in light mode too', (tester) async {
    await pump(tester, brightness: Brightness.light);

    expect(find.text('Financial Suite'), findsOneWidget);
    expectNoOverflow(tester);
  });
}
