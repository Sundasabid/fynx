// Audit reference: AUDIT_REPORT.md — H15 (four figures this screen stated
// about someone's money that nothing supported), M9 and H8.
//
// Most of these are regression guards for what it used to show: "DAILY
// TARGET 0 PKR" and "WEEKLY GOAL 0 PKR" on every plan ever opened, a
// timeline bar hardcoded a quarter full, an empty trimming section reading
// "AI analyzing details..." for ever, and a day count that went back up once
// the target date had passed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/money/money.dart';
import 'package:penny/core/utils/currency_helper.dart';
import 'package:penny/domain/entities/planned_purchase.dart';
import 'package:penny/presentation/pages/copilot/widgets/purchase_plan_view.dart';

import '../../../support/pump_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import '../../../support/account.dart';

PlannedPurchase purchase({
  String? advice,
  bool isAiLoading = false,
  DateTime? targetDate,
  num amount = 30000,
}) => PlannedPurchase(
  id: 'p1',
  name: 'Laptop',
  amountMinor: Money.fromMajor(amount),
  targetDate: targetDate ?? DateTime(2026, 12, 31),
  createdAt: DateTime(2026, 12, 1),
  aiAdvice: advice,
  isAiLoading: isAiLoading,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    PlannedPurchase subject, {
    DateTime? now,
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    await pumpScreen(
      tester,
      BlocProvider<AuthBloc>.value(
        // Every figure on the screen is labelled with the account's own
        // currency, which this is where the app keeps (audit H18).
        value: signedInAccount(),
        child: PurchasePlanView(
          purchase: subject,
          now: now ?? DateTime(2026, 12, 1),
        ),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
    );
    await tester.pump();
  }

  testWidgets('the targets are worked out, not read off the AI', (
    tester,
  ) async {
    await pump(tester, purchase(advice: 'Cut dining out.'));

    // 30,000 over the 30 days to the target. It used to say 0, because it
    // looked for a DAILY_TARGET: line the server never sends. The symbol is
    // the account's own, not a hardcoded PKR (audit H18).
    final rupee = CurrencyHelper.getSymbol('PKR');
    expect(
      find.text(Money.format(Money.fromMajor(1000), symbol: rupee)),
      findsOneWidget,
    );
    expect(
      find.text(Money.format(Money.fromMajor(7000), symbol: rupee)),
      findsOneWidget,
    );
    expect(find.textContaining('PKR'), findsNothing);
    expect(find.text('${rupee}0'), findsNothing);
    expectNoOverflow(tester);
  });

  testWidgets('the timeline reads where the plan actually is', (tester) async {
    await pump(
      tester,
      purchase(advice: 'Cut dining out.'),
      // Half way between 1 Dec and 31 Dec.
      now: DateTime(2026, 12, 16),
    );

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    // Was a hardcoded 0.25 on every plan, on any day.
    expect(bar.value, closeTo(0.5, 0.0001));
    expect(find.text('15 days remaining'), findsOneWidget);
  });

  testWidgets('a plan made today reads as nothing done yet', (tester) async {
    await pump(tester, purchase(advice: 'Cut dining out.'));

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0);
    expect(find.text('30 days remaining'), findsOneWidget);
  });

  testWidgets('an overdue plan says so instead of counting back up', (
    tester,
  ) async {
    await pump(
      tester,
      purchase(advice: 'Cut dining out.'),
      now: DateTime(2027, 1, 3),
    );

    // `.abs()` on the difference used to turn "3 days late" into "3 Days
    // Remaining".
    expect(find.text('3 days overdue'), findsOneWidget);
    expect(find.text('3 days remaining'), findsNothing);
    expectNoOverflow(tester);
  });

  testWidgets('and offers no daily target once the date has gone', (
    tester,
  ) async {
    await pump(
      tester,
      purchase(advice: 'Cut dining out.'),
      now: DateTime(2027, 1, 3),
    );

    // A target of 0 PKR a day would say there is nothing left to do.
    expect(find.text('DAILY TARGET'), findsNothing);
    expect(find.textContaining('target date has passed'), findsOneWidget);
  });

  testWidgets('due today is told apart from overdue', (tester) async {
    await pump(
      tester,
      purchase(advice: 'Cut dining out.'),
      now: DateTime(2026, 12, 31),
    );

    expect(find.text('Due today'), findsOneWidget);
    expect(find.text('The target date is today.'), findsOneWidget);
  });

  testWidgets('one day is singular', (tester) async {
    await pump(
      tester,
      purchase(advice: 'Cut dining out.'),
      now: DateTime(2026, 12, 30),
    );

    expect(find.text('1 day remaining'), findsOneWidget);
  });

  testWidgets('the advice is shown as the paragraph it is', (tester) async {
    await pump(
      tester,
      purchase(advice: 'Spend less on dining out and fuel this month.'),
    );

    expect(
      find.text('Spend less on dining out and fuel this month.'),
      findsOneWidget,
    );
    // The two sections that could never fill are gone, along with the
    // "AI analyzing details..." that sat in one of them for ever.
    expect(find.text('CATEGORY TRIMMING PLAN'), findsNothing);
    expect(find.text('ACTION STEPS'), findsNothing);
    expect(find.textContaining('analyzing'), findsNothing);
  });

  testWidgets('while it is being written, it says so', (tester) async {
    await pump(tester, purchase(isAiLoading: true));

    expect(
      find.textContaining('Working out where you could trim'),
      findsOneWidget,
    );
  });

  testWidgets('no advice at all leaves the plan standing', (tester) async {
    await pump(tester, purchase());

    // The figures are the app's own, so they do not depend on the model
    // having answered.
    expect(find.text('LAPTOP'), findsOneWidget);
    expect(find.text('DAILY TARGET'), findsOneWidget);
    expect(find.textContaining('Working out'), findsNothing);
    expectNoOverflow(tester);
  });

  testWidgets('it fits a small phone at a 2x system font', (tester) async {
    await pump(
      tester,
      purchase(advice: 'Spend less on dining out and fuel this month.'),
      textScale: 2.0,
      size: smallPhone,
    );

    expectNoOverflow(tester);
  });

  testWidgets('and reads in light mode', (tester) async {
    await pump(
      tester,
      purchase(advice: 'Cut dining out.'),
      brightness: Brightness.light,
    );

    expect(find.text('LAPTOP'), findsOneWidget);
    expectNoOverflow(tester);
  });
}
