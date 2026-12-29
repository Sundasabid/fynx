// What the balance screen shows while its figures are loading, after they
// have failed, and once they are in (audit H8).
//
// Like the dashboard, this screen had no loading state and no error state:
// every figure on it is derived from the transaction window, and that window
// was read straight out of the bloc. A cold start and a failed request each
// showed a balance of zero, a flat chart and "No spending recorded".
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/bloc/vault/vault_bloc.dart';
import 'package:penny/presentation/bloc/vault/vault_event.dart';
import 'package:penny/presentation/bloc/vault/vault_state.dart';
import 'package:penny/presentation/pages/balance/balance_page.dart';

import '../../../support/pump_screen.dart';

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

class _VaultBloc extends MockBloc<VaultEvent, VaultState>
    implements VaultBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Someone',
  currency: 'PKR',
);

/// Dated inside the current month, because the screen opens on "Month".
TransactionEntity _tx({
  String id = 't1',
  int amountMinor = 500000,
  bool isIncome = false,
  String category = 'Groceries',
}) => TransactionEntity(
  id: id,
  merchant: 'Shop',
  category: category,
  amountMinor: amountMinor,
  dateTime: DateTime(DateTime.now().year, DateTime.now().month, 2),
  paymentMethod: 'Cash',
  isIncome: isIncome,
  source: TransactionSource.manual,
);

TransactionState _window({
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
  TransactionState window, {
  int lockedInVaultsMinor = 0,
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

  final categories = _CategoryBloc();
  whenListen(
    categories,
    const Stream<CategoryState>.empty(),
    initialState: const CategoryState(status: CategoryStatus.loaded),
  );
  addTearDown(categories.close);

  final vaults = _VaultBloc();
  whenListen(
    vaults,
    const Stream<VaultState>.empty(),
    initialState: VaultState(
      isLoading: false,
      vaults: const [],
      totalSavedInVaultsMinor: lockedInVaultsMinor,
    ),
  );
  addTearDown(vaults.close);

  final auth = _AuthBloc();
  whenListen(
    auth,
    const Stream<AuthState>.empty(),
    initialState: const AuthState.authenticated(_user),
  );
  addTearDown(auth.close);

  await pumpScreen(
    tester,
    MultiBlocProvider(
      providers: [
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<CategoryBloc>.value(value: categories),
        BlocProvider<VaultBloc>.value(value: vaults),
        BlocProvider<AuthBloc>.value(value: auth),
      ],
      child: const BalancePage(),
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
    registerFallbackValue(LoadCategoriesRequested());
    registerFallbackValue(LoadVaultsRequested());
  });

  group('the three states', () {
    testWidgets('a cold start shows a labelled spinner, not a zero balance', (
      tester,
    ) async {
      await _pump(tester, _window(isLoading: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(CircularProgressIndicator)).label,
        contains('Working out your balance'),
      );
      expect(find.text('Financial Overview'), findsNothing);
      expect(find.text('No spending recorded'), findsNothing);
    });

    testWidgets('a failure shows the friendly message and a way back', (
      tester,
    ) async {
      final bloc = await _pump(
        tester,
        _window(failure: const NetworkFailure()),
      );

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('No spending recorded'), findsNothing);

      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const LoadTransactionsRequested())).called(1);
    });

    testWidgets('shows only the safe half of the failure', (tester) async {
      await _pump(
        tester,
        _window(
          failure: const ServerFailure(
            debugDetail: 'relation "transactions" does not exist',
          ),
        ),
      );

      expect(find.textContaining('relation'), findsNothing);
    });

    testWidgets('the figures appear once the window is in', (tester) async {
      await _pump(
        tester,
        _window(
          transactions: [
            _tx(id: 'i1', amountMinor: 20000000, isIncome: true),
            _tx(id: 'e1', amountMinor: 500000),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Financial Overview'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Weekly Cash Flow'), findsOneWidget);
    });

    testWidgets('an account with no spending still gets the screen', (
      tester,
    ) async {
      await _pump(tester, _window());
      await tester.pumpAndSettle();

      expect(find.text('Financial Overview'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('the month and all-time switch', () {
    testWidgets('says what it is showing and what tapping would do', (
      tester,
    ) async {
      await _pump(tester, _window(transactions: [_tx()]));
      await tester.pumpAndSettle();

      final semantics = tester.getSemantics(find.text('Month'));
      expect(semantics.label, contains('Showing this month'));
      expect(semantics.hint, contains('Switch to all time'));
    });

    testWidgets('is at least 48 high', (tester) async {
      await _pump(tester, _window(transactions: [_tx()]));
      await tester.pumpAndSettle();

      final switcher = find
          .ancestor(of: find.text('Month'), matching: find.byType(InkWell))
          .first;
      expect(
        tester.getSize(switcher).height,
        greaterThanOrEqualTo(48),
        reason: 'it was a 32-high target with no semantics at all',
      );
    });
  });

  group('the awkward sizes', () {
    testWidgets('the figures on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _window(
          transactions: [
            _tx(id: 'i1', amountMinor: 123456789, isIncome: true),
            _tx(id: 'e1', amountMinor: 9876543),
          ],
        ),
        lockedInVaultsMinor: 5000000,
        size: smallPhone,
        textScale: 2.0,
      );
      await tester.pumpAndSettle();

      expectNoOverflow(tester);
    });

    testWidgets('a cold start on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _window(isLoading: true),
        size: smallPhone,
        textScale: 2.0,
      );

      expectNoOverflow(tester);
    });

    testWidgets('a failure on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _window(failure: const NetworkFailure()),
        size: smallPhone,
        textScale: 2.0,
      );

      expect(find.text('Retry'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('the figures in light mode', (tester) async {
      await _pump(
        tester,
        _window(transactions: [_tx()]),
        brightness: Brightness.light,
      );
      await tester.pumpAndSettle();

      expect(find.text('Financial Overview'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('the figures on a tablet', (tester) async {
      await _pump(tester, _window(transactions: [_tx()]), size: tablet);
      await tester.pumpAndSettle();

      expect(find.text('Financial Overview'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
