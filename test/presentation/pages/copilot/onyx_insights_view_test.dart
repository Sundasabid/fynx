// Audit reference: AUDIT_REPORT.md — H27 (three nested BlocBuilders, a streak
// recomputed inside `build`, and a neon "VIEW ALL" that did nothing), M9 and
// H8. The rewards catalogue these tests find on screen is H21, flagged and
// waiting on a product decision — the tests record what it says today.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/penny_challenge.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/copilot/copilot_bloc.dart';
import 'package:penny/presentation/bloc/copilot/copilot_event.dart';
import 'package:penny/presentation/bloc/copilot/copilot_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/pages/copilot/onyx_insights_page.dart';
import 'package:penny/presentation/pages/copilot/widgets/onyx_balance_card.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _CopilotBloc extends MockBloc<CopilotEvent, CopilotState>
    implements CopilotBloc {}

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

TransactionEntity _on(DateTime when) => TransactionEntity(
  id: when.toIso8601String(),
  merchant: 'Shop',
  category: 'Groceries',
  amountMinor: 10000,
  dateTime: when,
  paymentMethod: 'Cash',
  isIncome: false,
  source: TransactionSource.manual,
);

PennyChallenge _challenge({required bool completed}) => PennyChallenge(
  id: completed ? 'done' : 'open',
  title: 'No coffee week',
  description: 'Skip the café for seven days.',
  weekStart: DateTime(2026, 12, 28),
  isCompleted: completed,
);

void main() {
  Future<void> pump(
    WidgetTester tester, {
    int points = 0,
    List<PennyChallenge> challenges = const [],
    List<TransactionEntity> transactions = const [],
    double textScale = 1.0,
    Size size = const Size(390, 1400),
  }) async {
    final copilot = _CopilotBloc();
    whenListen(
      copilot,
      const Stream<CopilotState>.empty(),
      initialState: CopilotLoaded(healthScore: 70, challenges: challenges),
    );
    addTearDown(copilot.close);

    final transactionBloc = _TransactionBloc();
    whenListen(
      transactionBloc,
      const Stream<TransactionState>.empty(),
      initialState: TransactionState.initial().copyWith(
        recentTransactions: transactions,
      ),
    );
    addTearDown(transactionBloc.close);

    final auth = signedInAccount(onyxPoints: points);
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<CopilotBloc>.value(value: copilot),
          BlocProvider<TransactionBloc>.value(value: transactionBloc),
          BlocProvider<AuthBloc>.value(value: auth),
        ],
        child: const OnyxInsightsView(),
      ),
      textScale: textScale,
      size: size,
      disableAnimations: true,
    );
    await tester.pump();
  }

  group('the balance card', () {
    testWidgets('shows the total and the rank it earns', (tester) async {
      await pump(tester, points: 1200);

      expect(find.text('1200'), findsOneWidget);
      expect(find.text('TOTAL ONYX EARNED'), findsOneWidget);
      expect(find.text('LVL 3: STRATEGIST'), findsOneWidget);
    });

    testWidgets('a new account reads level one, not a blank', (tester) async {
      await pump(tester);

      // Scoped to the card: the challenges stat box also reads nought.
      expect(
        find.descendant(
          of: find.byType(OnyxBalanceCard),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(find.text('LVL 1: STRATEGIST'), findsOneWidget);
    });

    testWidgets('reads as one sentence to a screen reader', (tester) async {
      await pump(tester, points: 1200);
      final handle = tester.ensureSemantics();

      expect(
        find.bySemanticsLabel(RegExp('1200 Onyx earned. Level 3, STRATEGIST')),
        findsOneWidget,
      );

      handle.dispose();
    });
  });

  group('the stats', () {
    testWidgets('count only the challenges that were finished', (tester) async {
      await pump(
        tester,
        challenges: [_challenge(completed: true), _challenge(completed: false)],
      );

      expect(find.text('1'), findsOneWidget);
      expect(find.text('Challenges'), findsOneWidget);
    });

    testWidgets('read the streak off the transactions', (tester) async {
      final today = DateTime.now();
      await pump(
        tester,
        transactions: [
          _on(today),
          _on(today.subtract(const Duration(days: 1))),
          _on(today.subtract(const Duration(days: 2))),
        ],
      );

      expect(find.text('3 Days'), findsOneWidget);
    });

    testWidgets('an account with nothing logged reads nought days', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text('0 Days'), findsOneWidget);
    });
  });

  group('the rewards section', () {
    testWidgets('no longer offers a VIEW ALL that does nothing', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text('Onyx Rewards'), findsOneWidget);
      expect(find.text('VIEW ALL'), findsNothing);
    });

    testWidgets('still lists the three rewards (audit H21)', (tester) async {
      await pump(tester, size: const Size(390, 2000));

      expect(find.text('Onyx Cashback'), findsOneWidget);
      expect(find.text('Premium Tee'), findsOneWidget);
      expect(find.text('Glass Theme'), findsOneWidget);
    });

    testWidgets('promises no rupee figure it cannot pay (audit H21)', (
      tester,
    ) async {
      await pump(tester, size: const Size(390, 2000));

      // The old subtitle read "Convert to 5,000 PKR" under a neon pill, with
      // no redemption anywhere in the app or the backend.
      expect(find.textContaining('PKR'), findsNothing);
      expect(find.textContaining('5,000'), findsNothing);
    });

    testWidgets('says plainly that redeeming is not open yet (audit H21)', (
      tester,
    ) async {
      await pump(tester, size: const Size(390, 2000));

      expect(
        find.text(
          'Redeeming is not open yet. Your Onyx keeps adding up until it is.',
        ),
        findsOneWidget,
      );
      expect(find.text('SOON'), findsNWidgets(3));
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(tester, points: 12500, textScale: 2.0, size: smallPhone);
      await tester.pump();

      expectNoOverflow(tester);
    });
  });
}
