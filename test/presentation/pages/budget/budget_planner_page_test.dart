// What the budget screen shows in each of its states, and that the sheet
// behind "Add New Category Budget" is a form rather than a button that
// silently does nothing (audit H8, M4).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/budget.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/budget/budget_bloc.dart';
import 'package:penny/presentation/bloc/budget/budget_event.dart';
import 'package:penny/presentation/bloc/budget/budget_state.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/pages/budget/budget_planner_page.dart';
import 'package:penny/presentation/pages/budget/widgets/budget_category_card.dart';

import '../../../support/pump_screen.dart';

class _BudgetBloc extends MockBloc<BudgetEvent, BudgetState>
    implements BudgetBloc {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Someone',
  currency: 'PKR',
  monthlyIncomeMinor: 20000000,
);

BudgetEntity _budget({
  String id = 'b1',
  String category = 'Food',
  int limitMinor = 1000000,
  int spentMinor = 400000,
}) => BudgetEntity(
  id: id,
  category: category,
  limitMinor: limitMinor,
  spentMinor: spentMinor,
);

CategoryEntity _category(String name) => CategoryEntity(
  id: name,
  name: name,
  iconCodePoint: '0xe000',
  colorHex: '#00E5FF',
  type: CategoryType.expense,
);

class _Pumped {
  const _Pumped(this.budgets);
  final _BudgetBloc budgets;
}

Future<_Pumped> _pump(
  WidgetTester tester,
  BudgetState state, {
  List<CategoryEntity> categories = const [],
  CategoryStatus categoryStatus = CategoryStatus.loaded,
  Brightness brightness = Brightness.dark,
  double textScale = 1.0,
  Size size = phone,
}) async {
  final budgets = _BudgetBloc();
  whenListen(budgets, const Stream<BudgetState>.empty(), initialState: state);
  addTearDown(budgets.close);

  final categoryBloc = _CategoryBloc();
  whenListen(
    categoryBloc,
    const Stream<CategoryState>.empty(),
    initialState: CategoryState(status: categoryStatus, categories: categories),
  );
  addTearDown(categoryBloc.close);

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

  await pumpScreen(
    tester,
    const BudgetPlannerPage(),
    brightness: brightness,
    textScale: textScale,
    size: size,
    // Above the Navigator, as main.dart has them: the add sheet is a route
    // and reads BudgetBloc and CategoryBloc from its own context.
    aboveNavigator: (app) => MultiBlocProvider(
      providers: [
        BlocProvider<BudgetBloc>.value(value: budgets),
        BlocProvider<CategoryBloc>.value(value: categoryBloc),
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<AuthBloc>.value(value: auth),
      ],
      child: app,
    ),
  );
  return _Pumped(budgets);
}

void main() {
  setUpAll(() {
    registerFallbackValue(LoadBudgetsRequested());
    registerFallbackValue(const LoadTransactionsRequested());
    registerFallbackValue(LoadCategoriesRequested());
  });

  group('the four states', () {
    testWidgets('a first load shows a labelled spinner, not a zero budget', (
      tester,
    ) async {
      await _pump(tester, const BudgetState(isLoading: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(CircularProgressIndicator)).label,
        contains('Loading budgets'),
      );
      expect(find.text('Remaining Budget'), findsNothing);
    });

    testWidgets('a failure shows the friendly message and a way back', (
      tester,
    ) async {
      final pumped = await _pump(
        tester,
        const BudgetState(failure: NetworkFailure()),
      );

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('Remaining Budget'), findsNothing);

      await tester.tap(find.text('Retry'));
      verify(() => pumped.budgets.add(any())).called(greaterThan(0));
    });

    testWidgets('shows only the safe half of the failure', (tester) async {
      await _pump(
        tester,
        const BudgetState(
          failure: ServerFailure(debugDetail: 'relation "budgets" not found'),
        ),
      );

      expect(find.textContaining('relation'), findsNothing);
    });

    testWidgets('no budgets yet points at the add button', (tester) async {
      await _pump(tester, const BudgetState());

      expect(
        find.text('No budgets set yet.\nAdd one to start tracking!'),
        findsOneWidget,
      );
      expect(find.text('Add New Category Budget'), findsOneWidget);
      expect(find.byType(BudgetCategoryCard), findsNothing);
    });

    testWidgets('budgets appear with their totals', (tester) async {
      await _pump(
        tester,
        BudgetState(
          budgets: [
            _budget(),
            _budget(id: 'b2', category: 'Transport', limitMinor: 500000),
          ],
        ),
      );

      expect(find.byType(BudgetCategoryCard), findsNWidgets(2));
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      // 15,000 limit less 8,000 spent.
      expect(find.text('7,000.00'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });

  group('removing one', () {
    testWidgets('asks before it deletes, and names what it would delete', (
      tester,
    ) async {
      final pumped = await _pump(tester, BudgetState(budgets: [_budget()]));

      await tester.tap(find.byTooltip('Delete the Food budget'));
      await tester.pumpAndSettle();

      expect(find.text('Remove the Food budget?'), findsOneWidget);
      verifyNever(() => pumped.budgets.add(const DeleteBudgetRequested('b1')));

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => pumped.budgets.add(const DeleteBudgetRequested('b1')));
    });

    testWidgets('deletes once it is confirmed', (tester) async {
      final pumped = await _pump(tester, BudgetState(budgets: [_budget()]));

      await tester.tap(find.byTooltip('Delete the Food budget'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      verify(
        () => pumped.budgets.add(const DeleteBudgetRequested('b1')),
      ).called(1);
    });
  });

  group('the add sheet', () {
    Future<_Pumped> open(
      WidgetTester tester, {
      List<CategoryEntity> categories = const [],
      CategoryStatus categoryStatus = CategoryStatus.loaded,
    }) async {
      final pumped = await _pump(
        tester,
        const BudgetState(),
        categories: categories,
        categoryStatus: categoryStatus,
      );
      await tester.tap(find.text('Add New Category Budget'));
      await tester.pumpAndSettle();
      return pumped;
    }

    testWidgets('an empty limit is refused with a reason', (tester) async {
      final pumped = await open(tester, categories: [_category('Food')]);

      expect(find.text('New Budget'), findsOneWidget);

      await tester.tap(find.text('Set Budget'));
      await tester.pumpAndSettle();

      expect(find.text('A monthly limit is required.'), findsOneWidget);
      verifyNever(
        () => pumped.budgets.add(any(that: isA<SaveBudgetRequested>())),
      );
    });

    testWidgets('a limit that is not a number is refused with a reason', (
      tester,
    ) async {
      final pumped = await open(tester, categories: [_category('Food')]);

      await tester.enterText(find.byType(TextFormField), 'abc');
      await tester.tap(find.text('Set Budget'));
      await tester.pumpAndSettle();

      expect(find.text('Enter an amount like 250 or 250.50.'), findsOneWidget);
      verifyNever(
        () => pumped.budgets.add(any(that: isA<SaveBudgetRequested>())),
      );
    });

    testWidgets('a limit of zero is refused with a reason', (tester) async {
      final pumped = await open(tester, categories: [_category('Food')]);

      await tester.enterText(find.byType(TextFormField), '0');
      await tester.tap(find.text('Set Budget'));
      await tester.pumpAndSettle();

      expect(
        find.text('A monthly limit must be more than zero.'),
        findsOneWidget,
      );
      verifyNever(
        () => pumped.budgets.add(any(that: isA<SaveBudgetRequested>())),
      );
    });

    testWidgets('a good limit is saved in minor units', (tester) async {
      final pumped = await open(tester, categories: [_category('Food')]);

      await tester.enterText(find.byType(TextFormField), '2500.50');
      await tester.tap(find.text('Set Budget'));
      await tester.pumpAndSettle();

      verify(
        () => pumped.budgets.add(
          SaveBudgetRequested(
            const BudgetEntity(
              id: '',
              category: 'Food',
              limitMinor: 250050,
              spentMinor: 0,
            ),
          ),
        ),
      ).called(1);
      // The sheet closes on success.
      expect(find.text('New Budget'), findsNothing);
    });

    testWidgets('with no categories it says so instead of failing on tap', (
      tester,
    ) async {
      await open(tester);

      expect(
        find.textContaining('Add a category first'),
        findsOneWidget,
        reason: 'the selector used to be an empty box with no explanation',
      );
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Set Budget'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('while categories load it says that, not "add one first"', (
      tester,
    ) async {
      await open(tester, categoryStatus: CategoryStatus.loading);

      expect(find.textContaining('Loading your categories'), findsOneWidget);
    });
  });

  group('the awkward sizes', () {
    testWidgets('budgets on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        BudgetState(
          budgets: [
            _budget(category: 'Food and groceries', limitMinor: 123456789),
          ],
        ),
        size: smallPhone,
        textScale: 2.0,
      );

      expectNoOverflow(tester);
    });

    testWidgets('no budgets on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        const BudgetState(),
        size: smallPhone,
        textScale: 2.0,
      );

      expectNoOverflow(tester);
    });

    testWidgets('a failure on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        const BudgetState(failure: NetworkFailure()),
        size: smallPhone,
        textScale: 2.0,
      );

      expect(find.text('Retry'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('budgets in light mode', (tester) async {
      await _pump(
        tester,
        BudgetState(budgets: [_budget()]),
        brightness: Brightness.light,
      );

      expect(find.text('Food'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('budgets on a tablet', (tester) async {
      await _pump(tester, BudgetState(budgets: [_budget()]), size: tablet);

      expect(find.text('Food'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
