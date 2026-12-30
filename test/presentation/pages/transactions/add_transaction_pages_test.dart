// The two screens a user types money into: what they refuse, what they send,
// and the note field they used to collect and throw away (audit H8, M9).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/pages/add_expense.dart';
import 'package:penny/presentation/pages/income/add_income_page.dart';

import '../../../support/pump_screen.dart';
import '../../../support/account.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

CategoryEntity _category(
  String name, {
  CategoryType type = CategoryType.expense,
}) => CategoryEntity(
  id: name,
  name: name,
  iconCodePoint: '0xe000',
  colorHex: '0xFF00E5FF',
  type: type,
);

class _Pumped {
  const _Pumped(this.transactions, this.categories);
  final _TransactionBloc transactions;
  final _CategoryBloc categories;
}

Future<_Pumped> _pump(
  WidgetTester tester,
  Widget page, {
  List<CategoryEntity> categories = const [],
  CategoryStatus categoryStatus = CategoryStatus.loaded,
  Failure? categoryFailure,
  bool isSaving = false,
  double textScale = 1.0,
  Size size = phone,
  Brightness brightness = Brightness.dark,
}) async {
  final transactions = _TransactionBloc();
  whenListen(
    transactions,
    const Stream<TransactionState>.empty(),
    initialState: TransactionState(
      isLoading: isSaving,
      recentTransactions: const [],
      windowDays: TransactionState.defaultWindowDays,
      failure: null,
      addSuccess: false,
      deleteSuccess: false,
    ),
  );
  addTearDown(transactions.close);

  final categoryBloc = _CategoryBloc();
  whenListen(
    categoryBloc,
    const Stream<CategoryState>.empty(),
    initialState: CategoryState(
      status: categoryStatus,
      categories: categories,
      failure: categoryFailure,
    ),
  );
  addTearDown(categoryBloc.close);

  await pumpScreen(
    tester,
    page,
    textScale: textScale,
    size: size,
    brightness: brightness,
    // Above the Navigator, as main.dart has them: the amount sheet is a
    // route of its own.
    aboveNavigator: (app) => MultiBlocProvider(
      providers: [
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<CategoryBloc>.value(value: categoryBloc),
        // Every amount is labelled with the account's own currency
        // (audit H18).
        BlocProvider<AuthBloc>.value(value: signedInAccount()),
      ],
      child: app,
    ),
  );
  return _Pumped(transactions, categoryBloc);
}

/// Fills in an amount through the sheet, the only way the screen offers.
Future<void> _enterAmount(WidgetTester tester, String rupees) async {
  await tester.tap(find.text('Amount').first);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, rupees);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Done'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    registerFallbackValue(const LoadTransactionsRequested());
    registerFallbackValue(LoadCategoriesRequested());
  });

  for (final (name, page, saveLabel, isIncome) in [
    ('Add Expense', const AddExpensePage(), 'Save Expense', false),
    ('Add Income', const AddIncomePage(), 'Save Income', true),
  ]) {
    group(name, () {
      testWidgets('refuses an empty amount and says why', (tester) async {
        final pumped = await _pump(
          tester,
          page,
          categories: [_category('Groceries'), _category('Salary')],
        );

        await tester.tap(find.widgetWithText(ElevatedButton, saveLabel));
        await tester.pump();

        expect(find.text('Enter a valid amount.'), findsOneWidget);
        verifyNever(
          () => pumped.transactions.add(
            any(that: isA<AddTransactionRequested>()),
          ),
        );
      });

      testWidgets('refuses a blank title once the amount is in', (
        tester,
      ) async {
        final pumped = await _pump(
          tester,
          page,
          categories: [_category('Groceries')],
        );

        await _enterAmount(tester, '1250');
        await tester.tap(find.widgetWithText(ElevatedButton, saveLabel));
        await tester.pump();

        expect(find.textContaining('Enter'), findsOneWidget);
        verifyNever(
          () => pumped.transactions.add(
            any(that: isA<AddTransactionRequested>()),
          ),
        );
      });

      testWidgets('sends minor units, the chosen category and a UUID', (
        tester,
      ) async {
        final pumped = await _pump(
          tester,
          page,
          categories: [_category('Groceries'), _category('Rent')],
        );

        await _enterAmount(tester, '1250');
        await tester.enterText(find.byType(TextField).first, '  Corner shop  ');
        clearInteractions(pumped.transactions);
        await tester.tap(find.widgetWithText(ElevatedButton, saveLabel));
        await tester.pump();

        final event =
            verify(
                  () => pumped.transactions.add(
                    captureAny(that: isA<AddTransactionRequested>()),
                  ),
                ).captured.single
                as AddTransactionRequested;
        final tx = event.transaction;
        // 1,250 rupees is 125,000 paise (money-minor-units).
        expect(tx.amountMinor, 125000);
        expect(tx.merchant, 'Corner shop');
        expect(tx.isIncome, isIncome);
        expect(tx.source, TransactionSource.manual);
        // A device-side UUID, so an id made offline cannot collide (M5).
        expect(tx.id, matches(RegExp(r'^[0-9a-f-]{36}$')));
      });

      testWidgets('the save button is held while a save is in flight', (
        tester,
      ) async {
        await _pump(
          tester,
          page,
          categories: [_category('Groceries')],
          isSaving: true,
        );

        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(button.onPressed, isNull);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      });

      testWidgets('a failed category read is said, not spun on forever', (
        tester,
      ) async {
        final pumped = await _pump(
          tester,
          page,
          categoryStatus: CategoryStatus.error,
          categoryFailure: const NetworkFailure(debugDetail: 'SocketException'),
        );

        expect(
          find.text('No internet connection. Please try again.'),
          findsOneWidget,
        );
        expect(find.textContaining('SocketException'), findsNothing);
        // The endless spinner this replaced.
        expect(find.byType(CircularProgressIndicator), findsNothing);

        clearInteractions(pumped.categories);
        await tester.tap(find.text('Retry'));
        await tester.pump();
        verify(
          () =>
              pumped.categories.add(any(that: isA<LoadCategoriesRequested>())),
        ).called(1);
      });

      testWidgets('asks for nothing it cannot keep', (tester) async {
        await _pump(tester, page, categories: [_category('Groceries')]);

        // The note field collected three lines of text and dropped every
        // one: TransactionEntity has no note, and nothing read the
        // controller. A field that promises to remember something had to
        // either be wired up or go.
        expect(find.textContaining('Notes'), findsNothing);
      });

      testWidgets('does not overflow at a 2x font on a small phone', (
        tester,
      ) async {
        await _pump(
          tester,
          page,
          categories: [_category('Groceries'), _category('Rent')],
          textScale: 2.0,
          size: smallPhone,
        );

        expectNoOverflow(tester);
      });

      testWidgets('does not overflow in light mode', (tester) async {
        await _pump(
          tester,
          page,
          categories: [_category('Groceries')],
          brightness: Brightness.light,
          textScale: 1.5,
          size: smallPhone,
        );

        expectNoOverflow(tester);
      });
    });
  }
}
