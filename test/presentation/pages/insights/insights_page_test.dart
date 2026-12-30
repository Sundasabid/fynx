// What the insights screen shows in each of its states, and that the two
// buttons on an insight card do what they say (audit H8).
//
// The screen has two blocs stacked: the transaction window has to arrive
// before the engine can say anything about it, so there are two loading
// states, two failures and two kinds of empty. All six are here.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/insight.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/presentation/bloc/budget/budget_bloc.dart';
import 'package:penny/presentation/bloc/budget/budget_event.dart';
import 'package:penny/presentation/bloc/budget/budget_state.dart';
import 'package:penny/presentation/bloc/insight/insight_bloc.dart';
import 'package:penny/presentation/bloc/insight/insight_event.dart';
import 'package:penny/presentation/bloc/insight/insight_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/pages/insights/insights_page.dart';
import 'package:penny/presentation/pages/insights/widgets/insight_card.dart';

import '../../../support/pump_screen.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import '../../../support/account.dart';

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _InsightBloc extends MockBloc<InsightEvent, InsightState>
    implements InsightBloc {}

class _BudgetBloc extends MockBloc<BudgetEvent, BudgetState>
    implements BudgetBloc {}

InsightEntity _insight({
  String id = 'i1',
  String title = 'Food is up 40% this month',
  InsightType type = InsightType.trend,
  InsightPriority priority = InsightPriority.medium,
  InsightImpact impact = InsightImpact.warning,
  InsightActionType action = InsightActionType.setBudget,
  Map<String, dynamic> metadata = const {},
}) => InsightEntity(
  id: id,
  title: title,
  description: 'You have spent more on food than in any month this year.',
  type: type,
  impact: impact,
  createdAt: DateTime(2026, 12, 20),
  priority: priority,
  actionType: action,
  metadata: metadata,
);

TransactionEntity _tx({String id = 't1'}) => TransactionEntity(
  id: id,
  merchant: 'Shop',
  category: 'Food',
  amountMinor: 120000,
  dateTime: DateTime(2026, 12, 20),
  paymentMethod: 'Cash',
  isIncome: false,
  source: TransactionSource.manual,
);

TransactionState _window({
  bool isLoading = false,
  List<TransactionEntity>? transactions,
  Failure? failure,
}) => TransactionState(
  isLoading: isLoading,
  recentTransactions: transactions ?? [_tx()],
  windowDays: TransactionState.defaultWindowDays,
  failure: failure,
  addSuccess: false,
  deleteSuccess: false,
);

class _Pumped {
  const _Pumped(this.insights, this.transactions);
  final _InsightBloc insights;
  final _TransactionBloc transactions;
}

Future<_Pumped> _pump(
  WidgetTester tester, {
  required TransactionState window,
  required InsightState insightState,
  Brightness brightness = Brightness.dark,
  double textScale = 1.0,
  Size size = phone,
}) async {
  final transactions = _TransactionBloc();
  whenListen(
    transactions,
    const Stream<TransactionState>.empty(),
    initialState: window,
  );
  addTearDown(transactions.close);

  final insights = _InsightBloc();
  whenListen(
    insights,
    const Stream<InsightState>.empty(),
    initialState: insightState,
  );
  addTearDown(insights.close);

  final budgets = _BudgetBloc();
  whenListen(
    budgets,
    const Stream<BudgetState>.empty(),
    initialState: const BudgetState(),
  );
  addTearDown(budgets.close);

  await pumpScreen(
    tester,
    MultiBlocProvider(
      providers: [
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<InsightBloc>.value(value: insights),
        BlocProvider<BudgetBloc>.value(value: budgets),
        // The figures carry the account's own currency (audit H18).
        BlocProvider<AuthBloc>.value(value: signedInAccount()),
      ],
      child: const InsightsPage(),
    ),
    brightness: brightness,
    textScale: textScale,
    size: size,
  );
  return _Pumped(insights, transactions);
}

void main() {
  setUpAll(() {
    registerFallbackValue(GenerateInsightsRequested(month: DateTime(2026, 12)));
    registerFallbackValue(const LoadTransactionsRequested());
  });

  group('waiting for the transaction window', () {
    testWidgets('shows a labelled spinner, not "no trends yet"', (
      tester,
    ) async {
      await _pump(
        tester,
        window: _window(isLoading: true, transactions: const []),
        insightState: InsightInitial(),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(CircularProgressIndicator)).label,
        contains('Working out your insights'),
      );
      expect(find.text('No trends to analyze yet!'), findsNothing);
    });

    testWidgets('a failed window is a failure, not an empty account', (
      tester,
    ) async {
      final pumped = await _pump(
        tester,
        window: _window(
          transactions: const [],
          failure: const NetworkFailure(),
        ),
        insightState: InsightInitial(),
      );

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('No trends to analyze yet!'), findsNothing);

      // Retry has to reload the window first: the engine only ever reads what
      // the window already holds.
      await tester.tap(find.text('Retry'));
      verify(
        () => pumped.transactions.add(const LoadTransactionsRequested()),
      ).called(1);
      verify(() => pumped.insights.add(any())).called(greaterThan(0));
    });

    testWidgets('an account with no transactions is told what to do', (
      tester,
    ) async {
      await _pump(
        tester,
        window: _window(transactions: const []),
        insightState: InsightInitial(),
      );

      expect(find.text('No trends to analyze yet!'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('waiting for the engine', () {
    testWidgets('shows the spinner while it runs', (tester) async {
      await _pump(tester, window: _window(), insightState: InsightLoading());

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('an engine failure is no longer an endless spinner', (
      tester,
    ) async {
      // This state was unreachable until the bloc learned to catch a failure
      // inside the isolate (audit H8).
      final pumped = await _pump(
        tester,
        window: _window(),
        insightState: const InsightError(UnknownFailure()),
      );

      expect(find.text(const UnknownFailure().userMessage), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.tap(find.text('Retry'));
      verify(() => pumped.insights.add(any())).called(greaterThan(0));
    });

    testWidgets('shows only the safe half of the failure', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: const InsightError(
          UnknownFailure(debugDetail: 'Isolate exited without result'),
        ),
      );

      expect(find.textContaining('Isolate'), findsNothing);
    });
  });

  group('the feed', () {
    testWidgets('an insight becomes a card', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(insights: [_insight()]),
      );

      expect(find.byType(InsightCard), findsOneWidget);
      expect(find.text('Food is up 40% this month'), findsOneWidget);
    });

    testWidgets('nothing to flag reads as good news, not as a gap', (
      tester,
    ) async {
      await _pump(
        tester,
        window: _window(),
        insightState: const InsightLoaded(insights: []),
      );

      expect(find.text('All Clear!'), findsOneWidget);
      expect(find.byType(InsightCard), findsNothing);
    });

    testWidgets('a dismissed insight is gone from the feed', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(
          insights: [
            _insight(),
            _insight(id: 'i2', title: 'Second'),
          ],
          dismissedIds: const {'i2'},
        ),
      );

      expect(find.byType(InsightCard), findsOneWidget);
      expect(find.text('Second'), findsNothing);
    });

    testWidgets('the cross asks the bloc to dismiss that one insight', (
      tester,
    ) async {
      final pumped = await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(insights: [_insight()]),
      );

      await tester.tap(find.byTooltip('Dismiss this insight'));
      verify(
        () =>
            pumped.insights.add(const DismissInsightRequested(insightId: 'i1')),
      ).called(1);
    });

    testWidgets('high priority puts Clear Alerts within reach', (tester) async {
      final pumped = await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(
          insights: [_insight(priority: InsightPriority.high)],
        ),
      );

      expect(find.text('ACTION REQUIRED'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Clear Alerts')).height,
        greaterThanOrEqualTo(48),
      );

      await tester.tap(find.text('Clear Alerts'));
      verify(
        () => pumped.insights.add(const ClearAllAlertsRequested()),
      ).called(1);
    });

    testWidgets('a quiet month says so and offers nothing to clear', (
      tester,
    ) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(insights: [_insight()]),
      );

      expect(find.text('SPENDING STABLE'), findsOneWidget);
      expect(find.text('Clear Alerts'), findsNothing);
    });

    testWidgets('the velocity insight becomes the meter, not a card', (
      tester,
    ) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(
          insights: [
            _insight(
              id: 'v1',
              type: InsightType.velocity,
              title: 'Spending faster than the month',
              metadata: const {'time_ratio': 0.5, 'spend_ratio': 0.8},
            ),
          ],
        ),
      );

      expect(find.text('Spending faster than the month'), findsNothing);
      expect(find.byType(InsightCard), findsNothing);
      // The meter pushes the feed below the fold, so the line that says the
      // feed is empty has to be scrolled to.
      await tester.scrollUntilVisible(
        find.text('All Clear!'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('All Clear!'), findsOneWidget);
    });
  });

  group('the model-written notes', () {
    testWidgets('a skeleton stands in while they are fetched', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(insights: [_insight()], isAiLoading: true),
      );

      expect(find.text('DAILY FINANCIAL WISDOM'), findsOneWidget);
      expect(find.text("COACH'S PERSPECTIVE"), findsOneWidget);
    });

    testWidgets('the tip appears once it is in', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(
          insights: [_insight()],
          dailyTip: 'Pay yourself first.',
          aiCoachNote: 'Groceries are your lever this month.',
        ),
      );

      expect(find.textContaining('Pay yourself first.'), findsOneWidget);
      expect(find.text('Groceries are your lever this month.'), findsOneWidget);
    });

    testWidgets('no tip and no fetch means no hero card at all', (
      tester,
    ) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(insights: [_insight()]),
      );

      expect(find.text('DAILY FINANCIAL WISDOM'), findsNothing);
    });
  });

  group('the awkward sizes', () {
    testWidgets('a feed on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(
          insights: [
            _insight(priority: InsightPriority.high),
            _insight(id: 'i2', title: 'Second finding'),
          ],
          dailyTip: 'Pay yourself first, every single month without fail.',
          aiCoachNote: 'Groceries are your lever this month.',
        ),
        size: smallPhone,
        textScale: 2.0,
      );

      expectNoOverflow(tester);
    });

    testWidgets('no transactions on a small phone at a 2x font', (
      tester,
    ) async {
      await _pump(
        tester,
        window: _window(transactions: const []),
        insightState: InsightInitial(),
        size: smallPhone,
        textScale: 2.0,
      );

      expect(find.text('No trends to analyze yet!'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('a feed in light mode', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(insights: [_insight()]),
        brightness: Brightness.light,
      );

      expect(find.byType(InsightCard), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('a feed on a tablet', (tester) async {
      await _pump(
        tester,
        window: _window(),
        insightState: InsightLoaded(insights: [_insight()]),
        size: tablet,
      );

      expect(find.byType(InsightCard), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
