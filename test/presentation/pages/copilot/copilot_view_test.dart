// Audit reference: AUDIT_REPORT.md — H26 (an error state with nothing to do
// about it, a bare spinner, a blank screen for anything unmatched, and a
// "+ Plan" control that was not a button), M9 and H8.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/app/di.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/widgets/feedback/screen_state_views.dart';
import 'package:penny/domain/entities/credit_score.dart';
import 'package:penny/domain/repositories/credit_score_repository.dart';
import 'package:penny/presentation/bloc/budget/budget_bloc.dart';
import 'package:penny/presentation/bloc/budget/budget_event.dart';
import 'package:penny/presentation/bloc/budget/budget_state.dart';
import 'package:penny/presentation/bloc/copilot/copilot_bloc.dart';
import 'package:penny/presentation/bloc/copilot/copilot_event.dart';
import 'package:penny/presentation/bloc/copilot/copilot_state.dart';
import 'package:penny/presentation/bloc/debt/debt_bloc.dart';
import 'package:penny/presentation/bloc/debt/debt_event.dart';
import 'package:penny/presentation/bloc/debt/debt_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/bloc/vault/vault_bloc.dart';
import 'package:penny/presentation/bloc/vault/vault_event.dart';
import 'package:penny/presentation/bloc/vault/vault_state.dart';
import 'package:penny/presentation/pages/copilot/widgets/copilot_view.dart';
import 'package:penny/presentation/pages/copilot/widgets/plan_purchase_button.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _CopilotBloc extends MockBloc<CopilotEvent, CopilotState>
    implements CopilotBloc {}

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _VaultBloc extends MockBloc<VaultEvent, VaultState>
    implements VaultBloc {}

class _DebtBloc extends MockBloc<DebtEvent, DebtState> implements DebtBloc {}

class _BudgetBloc extends MockBloc<BudgetEvent, BudgetState>
    implements BudgetBloc {}

/// The credit-score card builds its own bloc from `get_it`, so the one
/// dependency that is not a bloc has to be registered.
class _ScoreRepository extends Mock implements CreditScoreRepository {}

void main() {
  late _CopilotBloc copilot;
  late _ScoreRepository scoreRepository;

  setUpAll(() {
    registerFallbackValue(LoadCopilotRequested());
    registerFallbackValue(
      CreditScoreSnapshot(
        monthKey: '2026-12',
        overallScore: 0,
        savedAt: DateTime(2026, 12, 1),
      ),
    );
  });

  setUp(() {
    copilot = _CopilotBloc();
    scoreRepository = _ScoreRepository();
    when(
      () => scoreRepository.getRecentSnapshots(months: any(named: 'months')),
    ).thenAnswer((_) async => const Ok(<CreditScoreSnapshot>[]));
    when(
      () => scoreRepository.saveSnapshot(any()),
    ).thenAnswer((_) async => const Ok(null));
    if (di.isRegistered<CreditScoreRepository>()) {
      di.unregister<CreditScoreRepository>();
    }
    di.registerSingleton<CreditScoreRepository>(scoreRepository);
  });

  tearDown(() {
    if (di.isRegistered<CreditScoreRepository>()) {
      di.unregister<CreditScoreRepository>();
    }
  });

  Future<void> pump(
    WidgetTester tester,
    CopilotState state, {
    double textScale = 1.0,
    Size size = const Size(390, 2400),
    Brightness brightness = Brightness.dark,
  }) async {
    whenListen(
      copilot,
      const Stream<CopilotState>.empty(),
      initialState: state,
    );
    addTearDown(copilot.close);

    final transactions = _TransactionBloc();
    whenListen(
      transactions,
      const Stream<TransactionState>.empty(),
      initialState: TransactionState.initial(),
    );
    addTearDown(transactions.close);

    final vaults = _VaultBloc();
    whenListen(
      vaults,
      const Stream<VaultState>.empty(),
      initialState: VaultState.initial(),
    );
    addTearDown(vaults.close);

    final debts = _DebtBloc();
    whenListen(
      debts,
      const Stream<DebtState>.empty(),
      initialState: DebtState.initial(),
    );
    addTearDown(debts.close);

    final budgets = _BudgetBloc();
    whenListen(
      budgets,
      const Stream<BudgetState>.empty(),
      initialState: const BudgetState(),
    );
    addTearDown(budgets.close);

    final auth = signedInAccount();
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<CopilotBloc>.value(value: copilot),
          BlocProvider<TransactionBloc>.value(value: transactions),
          BlocProvider<VaultBloc>.value(value: vaults),
          BlocProvider<DebtBloc>.value(value: debts),
          BlocProvider<BudgetBloc>.value(value: budgets),
        ],
        child: const CopilotView(),
      ),
      aboveNavigator: (app) => MultiBlocProvider(
        providers: [BlocProvider.value(value: auth)],
        child: app,
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    await tester.pump();
  }

  group('the four states', () {
    testWidgets('a first load says what it is doing', (tester) async {
      await pump(tester, CopilotInitial());

      // The label is what a screen reader announces, not visible text.
      expect(
        tester.widget<AppLoadingView>(find.byType(AppLoadingView)).label,
        'Reading your month',
      );
    });

    testWidgets('a failure says so and offers Retry, not a dead end', (
      tester,
    ) async {
      await pump(tester, const CopilotError(NetworkFailure()));

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('Retry asks the bloc to load again', (tester) async {
      await pump(tester, const CopilotError(NetworkFailure()));
      clearInteractions(copilot);

      await tester.tap(find.text('Retry'));
      await tester.pump();

      verify(() => copilot.add(any<LoadCopilotRequested>())).called(1);
    });

    testWidgets('an account with nothing planned is invited to plan', (
      tester,
    ) async {
      await pump(tester, const CopilotLoaded(healthScore: 70));

      expect(find.text('Planning a big purchase?'), findsOneWidget);
    });
  });

  group('planning a purchase', () {
    testWidgets('is a button a screen reader can find', (tester) async {
      await pump(tester, const CopilotLoaded(healthScore: 70));
      final handle = tester.ensureSemantics();

      final node = tester.getSemantics(find.byType(PlanPurchaseButton));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.label, 'Plan a purchase');

      handle.dispose();
    });

    testWidgets('is at least 48 logical pixels tall', (tester) async {
      await pump(tester, const CopilotLoaded(healthScore: 70));

      final size = tester.getSize(find.byType(PlanPurchaseButton));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(
        tester,
        const CopilotLoaded(healthScore: 70),
        textScale: 2.0,
        size: const Size(320, 3000),
      );
      await tester.pump();

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      await pump(
        tester,
        const CopilotLoaded(healthScore: 70),
        brightness: Brightness.light,
      );
      await tester.pump();

      expectNoOverflow(tester);
    });
  });
}
