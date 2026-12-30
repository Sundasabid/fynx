// The one paginated screen in the app, driven end to end: a real
// PaginatedListCubit over a fake repository, so what is tested is the page
// and the pagination together (audit H8, CLAUDE.md §6).
//
// A fake rather than a mock, because the behaviour under test is a sequence
// — page one, then page two, then no more — and a fake that hands out pages
// from a list says that far more clearly than three stubbed returns.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/core/widgets/transaction_item.dart';
import 'package:penny/presentation/pages/history/transaction_history_page.dart';

import '../../../support/pump_screen.dart';

/// That text inside a transaction row, rather than anywhere on the screen:
/// the search field holds whatever was typed into it, so a bare find.text
/// for a merchant name matches the field as well as the row.
Finder _row(String text) => find.descendant(
  of: find.byType(TransactionItem),
  matching: find.text(text),
);

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Someone',
  currency: 'PKR',
);

TransactionEntity _tx(int n) => TransactionEntity(
  id: 't$n',
  merchant: 'Merchant $n',
  category: n.isEven ? 'Groceries' : 'Transport',
  amountMinor: 100000 + n,
  dateTime: DateTime(2026, 12, 20).subtract(Duration(days: n)),
  paymentMethod: 'Cash',
  isIncome: false,
  source: TransactionSource.manual,
);

/// Hands out pages from a fixed list, and records what it was asked for.
class _FakeRepository implements TransactionRepository {
  _FakeRepository({required this.rows, this.failFirstPage, this.failNextPage});

  final List<TransactionEntity> rows;

  /// Matches PageRequest.defaultPageSize, which is what the screen asks for.
  static const int pageSize = 20;

  /// Returned instead of the first page, once, when set.
  Failure? failFirstPage;

  /// Returned instead of any page after the first, once, when set.
  Failure? failNextPage;

  final List<TransactionFilter> filtersSeen = [];
  final List<String?> cursorsSeen = [];

  @override
  Future<Result<PageResult<TransactionEntity>>> getTransactionPage(
    PageRequest request, {
    TransactionFilter filter = const TransactionFilter(),
  }) async {
    filtersSeen.add(filter);
    cursorsSeen.add(request.cursor);

    if (request.cursor == null && failFirstPage != null) {
      final failure = failFirstPage!;
      failFirstPage = null;
      return Err(failure);
    }
    if (request.cursor != null && failNextPage != null) {
      final failure = failNextPage!;
      failNextPage = null;
      return Err(failure);
    }

    final matching = rows.where(filter.matches).toList();
    final start = request.cursor == null ? 0 : int.parse(request.cursor!);
    final end = (start + pageSize).clamp(0, matching.length);
    final page = matching.sublist(start, end);

    return Ok(
      end >= matching.length
          ? PageResult<TransactionEntity>.last(page)
          : PageResult<TransactionEntity>(items: page, nextCursor: '$end'),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not used here');
}

CategoryEntity _category(String name) => CategoryEntity(
  id: name,
  name: name,
  iconCodePoint: '0xe586',
  colorHex: '0xFF4CAF50',
  type: CategoryType.expense,
);

Future<_TransactionBloc> _pump(
  WidgetTester tester,
  _FakeRepository repository, {
  Brightness brightness = Brightness.dark,
  double textScale = 1.0,
  Size size = phone,
  List<String> categories = const ['Groceries', 'Medical'],
}) async {
  final transactions = _TransactionBloc();
  whenListen(
    transactions,
    const Stream<TransactionState>.empty(),
    initialState: TransactionState.initial(),
  );
  addTearDown(transactions.close);

  final auth = _AuthBloc();
  whenListen(
    auth,
    const Stream<AuthState>.empty(),
    initialState: const AuthState.authenticated(_user),
  );
  addTearDown(auth.close);

  final categoryBloc = _CategoryBloc();
  whenListen(
    categoryBloc,
    const Stream<CategoryState>.empty(),
    initialState: CategoryState(
      status: CategoryStatus.loaded,
      categories: categories.map(_category).toList(),
    ),
  );
  addTearDown(categoryBloc.close);

  await pumpScreen(
    tester,
    const TransactionHistoryPage(),
    brightness: brightness,
    textScale: textScale,
    size: size,
    aboveNavigator: (app) => MultiBlocProvider(
      providers: [
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<AuthBloc>.value(value: auth),
        BlocProvider<CategoryBloc>.value(value: categoryBloc),
      ],
      child: RepositoryProvider<TransactionRepository>.value(
        value: repository,
        child: app,
      ),
    ),
  );
  return transactions;
}

void main() {
  setUpAll(() {
    registerFallbackValue(const LoadTransactionsRequested());
  });

  group('the first page', () {
    testWidgets('a loader while it is in flight, then the rows', (
      tester,
    ) async {
      final repository = _FakeRepository(rows: List.generate(5, (i) => _tx(i)));
      await _pump(tester, repository);

      // The cubit's fetch is a Future, so the first frame is the loader.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Merchant 0'), findsOneWidget);
      expect(repository.cursorsSeen, [null]);
    });

    testWidgets('asks for twenty rows, not the whole ledger', (tester) async {
      final repository = _FakeRepository(
        rows: List.generate(60, (i) => _tx(i)),
      );
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      // One page is on screen; the other forty rows were never fetched.
      expect(find.text('Merchant 0'), findsOneWidget);
      expect(find.text('Merchant 59'), findsNothing);
    });

    testWidgets('an empty account says so rather than spinning', (
      tester,
    ) async {
      await _pump(tester, _FakeRepository(rows: const []));
      await tester.pumpAndSettle();

      expect(find.text('No transactions found.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a failure offers Retry, and Retry asks again', (tester) async {
      final repository = _FakeRepository(
        rows: List.generate(3, (i) => _tx(i)),
        failFirstPage: const NetworkFailure(),
      );
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Merchant 0'), findsOneWidget);
      expect(find.text(const NetworkFailure().userMessage), findsNothing);
    });

    testWidgets('shows only the safe half of the failure', (tester) async {
      await _pump(
        tester,
        _FakeRepository(
          rows: const [],
          failFirstPage: const ServerFailure(
            debugDetail: 'relation "transactions" does not exist',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('relation'), findsNothing);
    });
  });

  group('the next page', () {
    testWidgets('is asked for before the user reaches the very bottom', (
      tester,
    ) async {
      final repository = _FakeRepository(
        rows: List.generate(45, (i) => _tx(i)),
      );
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      expect(repository.cursorsSeen, [null]);

      await tester.scrollUntilVisible(
        find.text('Merchant 19'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(repository.cursorsSeen.length, greaterThan(1));
      expect(find.text('Merchant 20'), findsOneWidget);
    });

    testWidgets('stops asking once the last page is in', (tester) async {
      final repository = _FakeRepository(
        rows: List.generate(22, (i) => _tx(i)),
      );
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Merchant 21'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final asked = repository.cursorsSeen.length;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(
        repository.cursorsSeen.length,
        asked,
        reason: 'nothing more to fetch, so nothing more should be requested',
      );
    });

    testWidgets('a failed page keeps the rows already loaded', (tester) async {
      final repository = _FakeRepository(
        rows: List.generate(45, (i) => _tx(i)),
        failNextPage: const TimeoutFailure(),
      );
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Merchant 19'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text(const TimeoutFailure().userMessage), findsOneWidget);
      // The first page is still there; a failed page two is not a blank list.
      await tester.scrollUntilVisible(
        find.text('Merchant 0'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Merchant 0'), findsOneWidget);
    });
  });

  group('searching and filtering', () {
    testWidgets('a search waits for the typing to stop, then asks the server', (
      tester,
    ) async {
      final repository = _FakeRepository(rows: List.generate(5, (i) => _tx(i)));
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      final asked = repository.cursorsSeen.length;
      await tester.enterText(find.byType(TextField).first, 'Merchant 3');

      // Still nothing: the debounce has not elapsed (audit H7).
      await tester.pump(const Duration(milliseconds: 100));
      expect(repository.cursorsSeen.length, asked);

      await tester.pumpAndSettle(const Duration(milliseconds: 400));

      expect(repository.cursorsSeen.length, greaterThan(asked));
      expect(repository.filtersSeen.last.search, 'Merchant 3');
      // A search is a query, not a filter over what was already loaded.
      expect(repository.cursorsSeen.last, isNull);
      // Scoped to the rows: the search field itself now holds this text too.
      expect(_row('Merchant 3'), findsOneWidget);
      expect(_row('Merchant 0'), findsNothing);
    });

    testWidgets('one keystroke per request would be four requests', (
      tester,
    ) async {
      final repository = _FakeRepository(rows: List.generate(5, (i) => _tx(i)));
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      final asked = repository.cursorsSeen.length;
      for (final term in ['M', 'Me', 'Mer', 'Merc']) {
        await tester.enterText(find.byType(TextField).first, term);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle(const Duration(milliseconds: 400));

      expect(
        repository.cursorsSeen.length - asked,
        1,
        reason: 'four keystrokes, one request',
      );
    });
  });

  group('filtering by category', () {
    /// The Category chip sits off the right edge of the filter bar on a
    /// phone, so it has to be scrolled to before it can be tapped.
    Future<void> openSheet(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Category'));
      await tester.pumpAndSettle();
    }

    testWidgets("offers the account's own categories, not a fixed six", (
      tester,
    ) async {
      await _pump(
        tester,
        _FakeRepository(rows: const []),
        categories: const ['Groceries', 'Medical'],
      );
      await tester.pumpAndSettle();

      await openSheet(tester);

      // "Medical" is the person's own; "Dining" was in the hardcoded list
      // and is not one of theirs (audit H28).
      expect(find.text('Medical'), findsOneWidget);
      expect(find.text('Dining'), findsNothing);
    });

    testWidgets('dismissing the sheet leaves the filter as it was', (
      tester,
    ) async {
      final repository = _FakeRepository(rows: const []);
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      await openSheet(tester);
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();
      expect(repository.filtersSeen.last.category, 'Groceries');

      // Swiping the sheet away used to come back as null, which the page
      // read as "all categories" and quietly cleared the filter.
      await openSheet(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(repository.filtersSeen.last.category, 'Groceries');
    });

    testWidgets('All Categories does clear it', (tester) async {
      final repository = _FakeRepository(rows: const []);
      await _pump(tester, repository);
      await tester.pumpAndSettle();

      await openSheet(tester);
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();

      await openSheet(tester);
      await tester.tap(find.text('All Categories'));
      await tester.pumpAndSettle();

      expect(repository.filtersSeen.last.category, isNull);
    });
  });

  group('deleting a row', () {
    testWidgets('asks first, and does nothing if the answer is no', (
      tester,
    ) async {
      final repository = _FakeRepository(rows: List.generate(3, (i) => _tx(i)));
      final bloc = await _pump(tester, repository);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Delete this transaction').first);
      await tester.pumpAndSettle();

      expect(find.text('Delete Transaction'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      verifyNever(() => bloc.add(any(that: isA<DeleteTransactionRequested>())));
    });

    testWidgets('deletes once it is confirmed', (tester) async {
      final repository = _FakeRepository(rows: List.generate(3, (i) => _tx(i)));
      final bloc = await _pump(tester, repository);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Delete this transaction').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      verify(
        () => bloc.add(any(that: isA<DeleteTransactionRequested>())),
      ).called(1);
    });
  });

  group('the awkward sizes', () {
    testWidgets('rows on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _FakeRepository(rows: List.generate(5, (i) => _tx(i))),
        size: smallPhone,
        textScale: 2.0,
      );
      await tester.pumpAndSettle();

      expectNoOverflow(tester);
    });

    testWidgets('an empty list on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _FakeRepository(rows: const []),
        size: smallPhone,
        textScale: 2.0,
      );
      await tester.pumpAndSettle();

      // The search field and the filter chips fill this screen at this
      // font, so the line is built but below the fold.
      await tester.scrollUntilVisible(
        find.text('No transactions found.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('No transactions found.'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('rows in light mode', (tester) async {
      await _pump(
        tester,
        _FakeRepository(rows: List.generate(3, (i) => _tx(i))),
        brightness: Brightness.light,
      );
      await tester.pumpAndSettle();

      expect(find.text('Merchant 0'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('rows on a tablet', (tester) async {
      await _pump(
        tester,
        _FakeRepository(rows: List.generate(3, (i) => _tx(i))),
        size: tablet,
      );
      await tester.pumpAndSettle();

      expect(find.text('Merchant 0'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
