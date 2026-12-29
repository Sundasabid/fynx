// What the dashboard shows while its figures are loading, after they have
// failed, and once they are in (audit H8).
//
// Before this it had no loading state and no error state at all: it read
// state.recentTransactions straight out of the bloc, so a cold start and a
// failed request each showed a confident zero — the same thing an account
// with no spending shows.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/widgets/cards/total_spend_card.dart';
import 'package:penny/domain/entities/insight.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/domain/entities/vault.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/insight/insight_bloc.dart';
import 'package:penny/presentation/bloc/insight/insight_event.dart';
import 'package:penny/presentation/bloc/insight/insight_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/bloc/vault/vault_bloc.dart';
import 'package:penny/presentation/bloc/vault/vault_event.dart';
import 'package:penny/presentation/bloc/vault/vault_state.dart';
import 'package:penny/presentation/pages/Dashboard/dashboard.dart';

import '../../../support/pump_screen.dart';

/// Lets the entry animations run without waiting for the screen to go still.
///
/// The chat button glows on an endless `repeat`, so pumpAndSettle never
/// returns here — it times out after ten minutes and fails the test.
Future<void> _settle(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 900));

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _InsightBloc extends MockBloc<InsightEvent, InsightState>
    implements InsightBloc {}

class _VaultBloc extends MockBloc<VaultEvent, VaultState>
    implements VaultBloc {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Hadeeq',
  currency: 'PKR',
  onyxPoints: 1240,
);

TransactionEntity _tx({String id = 't1', int amountMinor = 120000}) =>
    TransactionEntity(
      id: id,
      merchant: 'Shop',
      category: 'Food',
      amountMinor: amountMinor,
      dateTime: DateTime.now().subtract(const Duration(days: 1)),
      paymentMethod: 'Cash',
      isIncome: false,
      source: TransactionSource.manual,
    );

VaultEntity _vault(String name) => VaultEntity(
  id: name,
  name: name,
  targetAmountMinor: 1000000,
  savedAmountMinor: 250000,
  colorHex: '#00E5FF',
  iconName: 'savings',
  createdAt: DateTime(2026, 6, 1),
);

InsightEntity _alert() => InsightEntity(
  id: 'i1',
  title: 'Food is up 40%',
  description: 'More than any month this year.',
  type: InsightType.anomaly,
  impact: InsightImpact.warning,
  createdAt: DateTime(2026, 12, 20),
  priority: InsightPriority.high,
  actionType: InsightActionType.setBudget,
);

TransactionState _state({
  bool isLoading = false,
  List<TransactionEntity>? transactions,
  Failure? failure,
}) => TransactionState(
  isLoading: isLoading,
  recentTransactions: transactions ?? const [],
  windowDays: TransactionState.defaultWindowDays,
  failure: failure,
  addSuccess: false,
  deleteSuccess: false,
);

Future<_TransactionBloc> _pump(
  WidgetTester tester,
  TransactionState state, {
  InsightState? insightState,
  List<VaultEntity> vaults = const [],
  Brightness brightness = Brightness.dark,
  double textScale = 1.0,
  Size size = phone,
}) async {
  final transactions = _TransactionBloc();
  whenListen(
    transactions,
    const Stream<TransactionState>.empty(),
    initialState: state,
  );
  addTearDown(transactions.close);

  final auth = _AuthBloc();
  whenListen(
    auth,
    const Stream<AuthState>.empty(),
    initialState: const AuthState.authenticated(_user),
  );
  addTearDown(auth.close);

  final insights = _InsightBloc();
  whenListen(
    insights,
    const Stream<InsightState>.empty(),
    initialState: insightState ?? InsightInitial(),
  );
  addTearDown(insights.close);

  final vaultBloc = _VaultBloc();
  whenListen(
    vaultBloc,
    const Stream<VaultState>.empty(),
    initialState: VaultState(
      vaults: vaults,
      totalSavedInVaultsMinor: 0,
      isLoading: false,
    ),
  );
  addTearDown(vaultBloc.close);

  await pumpScreen(
    tester,
    MultiBlocProvider(
      providers: [
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<AuthBloc>.value(value: auth),
        BlocProvider<InsightBloc>.value(value: insights),
        BlocProvider<VaultBloc>.value(value: vaultBloc),
      ],
      child: const Scaffold(body: DashboardPage()),
    ),
    brightness: brightness,
    textScale: textScale,
    size: size,
  );
  return transactions;
}

void main() {
  setUpAll(() {
    registerFallbackValue(const LoadTransactionsRequested());
    registerFallbackValue(LoadVaultsRequested());
    registerFallbackValue(GenerateInsightsRequested(month: DateTime(2026, 12)));
  });

  group('the three states of the figures', () {
    testWidgets('a cold start shows a labelled spinner, not a zero', (
      tester,
    ) async {
      await _pump(tester, _state(isLoading: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(CircularProgressIndicator)).label,
        contains('Loading your spending'),
      );
      expect(find.byType(TotalSpendCard), findsNothing);
    });

    testWidgets('a failure shows the friendly message and a way back', (
      tester,
    ) async {
      final bloc = await _pump(tester, _state(failure: const NetworkFailure()));

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.byType(TotalSpendCard), findsNothing);

      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const LoadTransactionsRequested())).called(1);
    });

    testWidgets('shows only the safe half of the failure', (tester) async {
      await _pump(
        tester,
        _state(
          failure: const ServerFailure(
            debugDetail: 'relation "transactions" does not exist',
          ),
        ),
      );

      expect(find.textContaining('relation'), findsNothing);
    });

    testWidgets('the figures appear once the window is in', (tester) async {
      await _pump(tester, _state(transactions: [_tx()]));
      await _settle(tester);

      expect(find.byType(TotalSpendCard), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Quick Actions'), findsOneWidget);
    });

    testWidgets('an account with no spending still gets the figures', (
      tester,
    ) async {
      // Zero is the true answer here, so the card belongs on screen.
      await _pump(tester, _state());
      await _settle(tester);

      expect(find.byType(TotalSpendCard), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('the header, which never goes away', () {
    testWidgets('greets the user by name while the figures load', (
      tester,
    ) async {
      await _pump(tester, _state(isLoading: true));

      expect(find.text('Hadeeq'), findsOneWidget);
      expect(find.text('Assalam-o-Alaikum'), findsOneWidget);
    });

    testWidgets('and after they have failed', (tester) async {
      await _pump(tester, _state(failure: const NetworkFailure()));

      expect(find.text('Hadeeq'), findsOneWidget);
    });

    testWidgets('the Onyx pill says what its number means', (tester) async {
      await _pump(tester, _state(transactions: [_tx()]));
      await _settle(tester);

      expect(find.text('1240'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('1240')).label,
        contains('Onyx points'),
      );
    });

    testWidgets('the vault pill counts them, or invites you in', (
      tester,
    ) async {
      await _pump(
        tester,
        _state(transactions: [_tx()]),
        vaults: [_vault('Hajj'), _vault('Car')],
      );
      await _settle(tester);

      expect(find.text('2 Vaults'), findsOneWidget);
    });

    testWidgets('both pills are at least 48 high', (tester) async {
      await _pump(tester, _state(transactions: [_tx()]));
      await _settle(tester);

      for (final label in ['1240', 'Vault']) {
        final pill = find.ancestor(
          of: find.text(label),
          matching: find.byType(GestureDetector),
        );
        expect(
          tester.getSize(pill.first).height,
          greaterThanOrEqualTo(48),
          reason: 'the $label pill',
        );
      }
    });

    testWidgets('the bell says whether anything needs attention', (
      tester,
    ) async {
      await _pump(tester, _state(transactions: [_tx()]));
      await _settle(tester);

      expect(find.byTooltip('Insights'), findsOneWidget);
    });

    testWidgets('and says so differently when something does', (tester) async {
      await _pump(
        tester,
        _state(transactions: [_tx()]),
        insightState: InsightLoaded(insights: [_alert()]),
      );
      await _settle(tester);

      // Colour alone must not carry the meaning (CLAUDE.md §11).
      expect(find.byTooltip('Insights, with new alerts'), findsOneWidget);
    });
  });

  group('the awkward sizes', () {
    testWidgets('the figures on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _state(transactions: [_tx(amountMinor: 123456789)]),
        vaults: [_vault('Hajj')],
        size: smallPhone,
        textScale: 2.0,
      );
      await _settle(tester);

      expectNoOverflow(tester);
    });

    testWidgets('a cold start on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _state(isLoading: true),
        size: smallPhone,
        textScale: 2.0,
      );

      expectNoOverflow(tester);
    });

    testWidgets('a failure on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _state(failure: const NetworkFailure()),
        size: smallPhone,
        textScale: 2.0,
      );

      expect(find.text('Retry'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('the figures in light mode', (tester) async {
      await _pump(
        tester,
        _state(transactions: [_tx()]),
        brightness: Brightness.light,
      );
      await _settle(tester);

      expect(find.byType(TotalSpendCard), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('the figures on a tablet', (tester) async {
      await _pump(tester, _state(transactions: [_tx()]), size: tablet);
      await _settle(tester);

      expect(find.byType(TotalSpendCard), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
