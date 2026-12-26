// What the income screen shows in each of its states, that the month
// stepper and the all-time toggle actually change the total, and that both
// are controls a finger and a screen reader can use (audit H8, M12).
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
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/pages/income/income_overview_page.dart';

import '../../../support/pump_screen.dart';

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Someone',
  currency: 'PKR',
);

/// The month the screen opens on. The screen starts at DateTime.now(), so a
/// fixture pinned to a literal date would quietly stop being "this month".
final DateTime _thisMonth = DateTime(DateTime.now().year, DateTime.now().month);
DateTime get _lastMonth => DateTime(_thisMonth.year, _thisMonth.month - 1, 1);

TransactionEntity _tx({
  required String id,
  required int amountMinor,
  required DateTime on,
  bool isIncome = true,
  String merchant = 'Salary',
}) => TransactionEntity(
  id: id,
  merchant: merchant,
  category: isIncome ? 'Salary' : 'Food',
  amountMinor: amountMinor,
  dateTime: on,
  paymentMethod: 'Bank',
  isIncome: isIncome,
  source: TransactionSource.manual,
);

TransactionState _state({
  bool isLoading = false,
  List<TransactionEntity> transactions = const [],
  Failure? failure,
}) => TransactionState(
  isLoading: isLoading,
  recentTransactions: transactions,
  windowDays: TransactionState.defaultWindowDays,
  failure: failure,
  addSuccess: false,
  deleteSuccess: false,
);

Future<_TransactionBloc> _pump(
  WidgetTester tester,
  TransactionState state, {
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

  await pumpScreen(
    tester,
    MultiBlocProvider(
      providers: [
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<AuthBloc>.value(value: auth),
      ],
      child: const IncomeOverviewPage(),
    ),
    brightness: brightness,
    textScale: textScale,
    size: size,
  );
  return transactions;
}

void main() {
  setUpAll(() => registerFallbackValue(const LoadTransactionsRequested()));

  group('the four states', () {
    testWidgets('a first load shows a labelled spinner, not zero income', (
      tester,
    ) async {
      await _pump(tester, _state(isLoading: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(CircularProgressIndicator)).label,
        contains('Loading income'),
      );
      expect(find.text('TOTAL INCOME'), findsNothing);
    });

    testWidgets('a refresh over existing rows keeps them on screen', (
      tester,
    ) async {
      await _pump(
        tester,
        _state(
          isLoading: true,
          transactions: [_tx(id: 't1', amountMinor: 5000000, on: _thisMonth)],
        ),
      );

      // A spinner over rows the user is already reading would be a step back.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('TOTAL INCOME'), findsOneWidget);
    });

    testWidgets('a failure shows the friendly message and a way back', (
      tester,
    ) async {
      final bloc = await _pump(tester, _state(failure: const NetworkFailure()));

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);

      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const LoadTransactionsRequested())).called(1);
    });

    testWidgets('no income yet is said in words', (tester) async {
      await _pump(
        tester,
        _state(
          transactions: [
            _tx(
              id: 'e1',
              amountMinor: 120000,
              on: _thisMonth,
              isIncome: false,
              merchant: 'Groceries',
            ),
          ],
        ),
      );

      expect(find.text('No income recorded yet.'), findsOneWidget);
      // The card still shows, because zero is the true answer here.
      expect(find.text('TOTAL INCOME'), findsOneWidget);
      expect(find.text('Groceries'), findsNothing);
    });

    testWidgets('income rows appear newest first', (tester) async {
      await _pump(
        tester,
        _state(
          transactions: [
            _tx(
              id: 't1',
              amountMinor: 5000000,
              on: _thisMonth.add(const Duration(days: 2)),
              merchant: 'Salary',
            ),
            _tx(
              id: 't2',
              amountMinor: 1500000,
              on: _thisMonth.add(const Duration(days: 9)),
              merchant: 'Freelance',
            ),
          ],
        ),
      );

      expect(find.text('Salary'), findsOneWidget);
      expect(find.text('Freelance'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Freelance')).dy,
        lessThan(tester.getTopLeft(find.text('Salary')).dy),
      );
      expectNoOverflow(tester);
    });
  });

  group('the range the total covers', () {
    List<TransactionEntity> both() => [
      _tx(id: 'now', amountMinor: 5000000, on: _thisMonth),
      _tx(id: 'then', amountMinor: 2500000, on: _lastMonth),
    ];

    testWidgets('starts on this month alone', (tester) async {
      await _pump(tester, _state(transactions: both()));

      expect(find.text('MONTHLY'), findsOneWidget);
      expect(find.text('50,000'), findsOneWidget);
    });

    testWidgets('the toggle switches to every month together', (tester) async {
      await _pump(tester, _state(transactions: both()));

      await tester.tap(find.text('MONTHLY'));
      await tester.pumpAndSettle();

      expect(find.text('ALL TIME'), findsOneWidget);
      expect(find.text('75,000'), findsOneWidget);
    });

    testWidgets('stepping back a month changes what is counted', (
      tester,
    ) async {
      await _pump(tester, _state(transactions: both()));

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();

      expect(find.text('25,000'), findsOneWidget);

      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();

      expect(find.text('50,000'), findsOneWidget);
    });

    testWidgets('the month name follows the stepper', (tester) async {
      await _pump(tester, _state(transactions: both()));

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();

      expect(
        find.text(_monthLabel(_lastMonth)),
        findsOneWidget,
        reason: 'the pill must say which month the total is for',
      );
    });

    testWidgets('all time hides the month stepper, which means nothing there', (
      tester,
    ) async {
      await _pump(tester, _state(transactions: both()));

      await tester.tap(find.text('MONTHLY'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Previous month'), findsNothing);
      expect(find.byTooltip('Next month'), findsNothing);
    });
  });

  group('the controls are usable', () {
    testWidgets('both stepper arrows are at least 48 by 48', (tester) async {
      await _pump(
        tester,
        _state(
          transactions: [_tx(id: 't1', amountMinor: 5000000, on: _thisMonth)],
        ),
      );

      for (final tooltip in ['Previous month', 'Next month']) {
        final size = tester.getSize(find.byTooltip(tooltip));
        expect(
          size.width,
          greaterThanOrEqualTo(48),
          reason: '$tooltip is $size',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(48),
          reason: '$tooltip is $size',
        );
      }
    });

    testWidgets('a tap near the edge of an arrow still steps the month', (
      tester,
    ) async {
      await _pump(
        tester,
        _state(
          transactions: [
            _tx(id: 'now', amountMinor: 5000000, on: _thisMonth),
            _tx(id: 'then', amountMinor: 2500000, on: _lastMonth),
          ],
        ),
      );

      final arrow = tester.getRect(find.byTooltip('Previous month'));
      await tester.tapAt(Offset(arrow.left + 4, arrow.center.dy));
      await tester.pumpAndSettle();

      expect(find.text('25,000'), findsOneWidget);
    });

    testWidgets('the range toggle says what it does, not just what it is', (
      tester,
    ) async {
      await _pump(
        tester,
        _state(
          transactions: [_tx(id: 't1', amountMinor: 5000000, on: _thisMonth)],
        ),
      );

      expect(
        tester.getSemantics(find.text('MONTHLY')).label,
        contains('Switch to all time'),
      );
      expect(
        tester.getSemantics(find.text('MONTHLY')).flagsCollection.isButton,
        isTrue,
      );
    });
  });

  group('the awkward sizes', () {
    testWidgets('a scored month on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        _state(
          transactions: [
            _tx(id: 'now', amountMinor: 123456789, on: _thisMonth),
            _tx(id: 'then', amountMinor: 2500000, on: _lastMonth),
          ],
        ),
        size: smallPhone,
        textScale: 2.0,
      );

      expectNoOverflow(tester);
    });

    testWidgets('no income on a small phone at a 2x font', (tester) async {
      await _pump(tester, _state(), size: smallPhone, textScale: 2.0);

      // The card alone fills this screen at this font, so the line is built
      // but below the fold. That it can be scrolled to is the point.
      await tester.scrollUntilVisible(
        find.text('No income recorded yet.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('No income recorded yet.'), findsOneWidget);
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

    testWidgets('income in light mode', (tester) async {
      await _pump(
        tester,
        _state(
          transactions: [_tx(id: 't1', amountMinor: 5000000, on: _thisMonth)],
        ),
        brightness: Brightness.light,
      );

      expect(find.text('Salary'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('income on a tablet', (tester) async {
      await _pump(
        tester,
        _state(
          transactions: [_tx(id: 't1', amountMinor: 5000000, on: _thisMonth)],
        ),
        size: tablet,
      );

      expect(find.text('Salary'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}

/// The pill's own spelling of a month.
String _monthLabel(DateTime month) {
  const names = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  return '${names[month.month - 1]} ${month.year}';
}
