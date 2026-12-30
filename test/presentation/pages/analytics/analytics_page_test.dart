// The analytics screen in each of its states (audit H8). It builds its own
// range cubit from the repository in scope, so the repository is what the
// test swaps.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/pages/analytics/analytics_page.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

/// Answers one window of history, or fails.
class _FakeRepository implements TransactionRepository {
  _FakeRepository({this.failure, this.transactions = const [], this.hold});

  final Failure? failure;
  final List<TransactionEntity> transactions;

  /// Completed by the test when it wants the answer to arrive, so the
  /// loading state can be looked at while the window is in flight.
  final Completer<void>? hold;
  int callsSeen = 0;

  @override
  Future<Result<List<TransactionEntity>>> getTransactionsBetween({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    int limit = kBoundedCollectionLimit,
  }) async {
    callsSeen++;
    await hold?.future;
    final error = failure;
    if (error != null) return Err(error);
    return Ok(transactions);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not used here');
}

TransactionEntity _expense(String merchant, int amountMinor, DateTime when) =>
    TransactionEntity(
      id: merchant,
      merchant: merchant,
      category: 'Food',
      amountMinor: amountMinor,
      dateTime: when,
      paymentMethod: 'Cash',
      isIncome: false,
      source: TransactionSource.manual,
      receiptId: null,
    );

/// The two things the screen reads from above it: the repository it builds
/// its range cubit from, and the categories the breakdown is named by.
Widget _screen({
  required TransactionRepository repository,
  required CategoryBloc categories,
  required AuthBloc auth,
}) => RepositoryProvider<TransactionRepository>.value(
  value: repository,
  child: MultiBlocProvider(
    providers: [
      BlocProvider<CategoryBloc>.value(value: categories),
      // The cards write amounts, and an amount is written in the account's
      // own currency (audit H18).
      BlocProvider<AuthBloc>.value(value: auth),
    ],
    child: const AnalyticsPage(),
  ),
);

void main() {
  Future<_FakeRepository> pump(
    WidgetTester tester, {
    Failure? failure,
    List<TransactionEntity> transactions = const [],
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    final repository = _FakeRepository(
      failure: failure,
      transactions: transactions,
    );

    final categories = _CategoryBloc();
    whenListen(
      categories,
      const Stream<CategoryState>.empty(),
      initialState: const CategoryState(
        status: CategoryStatus.loaded,
        categories: [],
      ),
    );
    addTearDown(categories.close);

    final auth = signedInAccount();
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      _screen(repository: repository, categories: categories, auth: auth),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    // initState asks for the window in a post-frame callback.
    await tester.pump();
    await tester.pump();
    return repository;
  }

  testWidgets('a first load shows a labelled spinner', (tester) async {
    final hold = Completer<void>();
    final repository = _FakeRepository(hold: hold);
    final categories = _CategoryBloc();
    whenListen(
      categories,
      const Stream<CategoryState>.empty(),
      initialState: const CategoryState(
        status: CategoryStatus.loaded,
        categories: [],
      ),
    );
    addTearDown(categories.close);

    final auth = signedInAccount();
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      _screen(repository: repository, categories: categories, auth: auth),
      disableAnimations: true,
    );
    await tester.pump(); // runs the post-frame load, which emits isLoading

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(CircularProgressIndicator)).label,
      contains('analytics'),
    );

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the range the screen opens on is this month', (tester) async {
    await pump(tester);

    final now = DateTime.now();
    final first = DateTime(now.year, now.month, 1);
    final last = DateTime(now.year, now.month + 1, 0);
    expect(
      find.textContaining(RegExp('${first.day}, ${first.year}')),
      findsOneWidget,
    );
    expect(find.textContaining('${last.year}'), findsWidgets);
  });

  testWidgets('a failed load says so and offers Retry', (tester) async {
    final repository = await pump(tester, failure: const NetworkFailure());

    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    // Nothing of the server's own wording reaches the screen (audit H2).
    expect(find.textContaining('Socket'), findsNothing);

    final before = repository.callsSeen;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();
    expect(repository.callsSeen, before + 1);
  });

  testWidgets('the charts appear once the history is in', (tester) async {
    final now = DateTime.now();
    await pump(
      tester,
      transactions: [
        _expense('Shop', 250000, DateTime(now.year, now.month, 2, 12)),
        _expense('Cafe', 50000, DateTime(now.year, now.month, 3, 12)),
      ],
    );

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expectNoOverflow(tester);
  });

  testWidgets('an account with no history still renders', (tester) async {
    await pump(tester);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expectNoOverflow(tester);
  });

  testWidgets('the range row is a button a screen reader can read', (
    tester,
  ) async {
    await pump(tester);

    final row = find.bySemanticsLabel(RegExp('Date range'));
    expect(row, findsOneWidget);
  });

  testWidgets('a small phone at a 2x font scrolls instead of overflowing', (
    tester,
  ) async {
    await pump(tester, textScale: 2.0, size: smallPhone);
    expectNoOverflow(tester);
  });

  testWidgets('it reads in light mode too', (tester) async {
    await pump(tester, brightness: Brightness.light);
    expectNoOverflow(tester);
  });
}
