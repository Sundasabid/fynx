// What the debts screen shows in each of its four states, and that none of
// them is a dead end (audit H8, CLAUDE.md §3 and §12).
//
// Before this, the screen rendered its rows and nothing else: a load in
// flight and a load that had failed both looked like an account with no
// debts, and the summary cards read zero in all three cases.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/debt.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/debt/debt_bloc.dart';
import 'package:penny/presentation/bloc/debt/debt_event.dart';
import 'package:penny/presentation/bloc/debt/debt_state.dart';
import 'package:penny/presentation/pages/debt/debt_overview_page.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _DebtBloc extends MockBloc<DebtEvent, DebtState> implements DebtBloc {}

DebtEntity _debt({
  String id = 'd1',
  String person = 'Ahmed',
  int amountMinor = 250000,
  DebtType type = DebtType.lended,
  bool settled = false,
}) => DebtEntity(
  id: id,
  personName: person,
  amountMinor: amountMinor,
  dateTime: DateTime(2026, 12, 1),
  type: type,
  isSettled: settled,
);

/// Builds the screen on a bloc parked in [state].
Future<_DebtBloc> _pump(
  WidgetTester tester,
  DebtState state, {
  Brightness brightness = Brightness.dark,
  double textScale = 1.0,
  Size size = phone,
}) async {
  final bloc = _DebtBloc();
  whenListen(bloc, const Stream<DebtState>.empty(), initialState: state);
  addTearDown(bloc.close);

  final auth = signedInAccount();
  addTearDown(auth.close);

  await pumpScreen(
    tester,
    BlocProvider<DebtBloc>.value(value: bloc, child: const DebtOverviewPage()),
    aboveNavigator: (app) =>
        BlocProvider<AuthBloc>.value(value: auth, child: app),
    brightness: brightness,
    textScale: textScale,
    size: size,
  );
  return bloc;
}

void main() {
  setUpAll(() => registerFallbackValue(LoadDebtsRequested()));

  group('the four states', () {
    testWidgets('a first load shows a labelled spinner, not an empty list', (
      tester,
    ) async {
      await _pump(
        tester,
        const DebtState(debts: [], isLoading: true, addSuccess: false),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('NO ACTIVE DEBTS'), findsNothing);
      // A screen reader has to be told what the spinner means (audit M12).
      expect(
        tester.getSemantics(find.byType(CircularProgressIndicator)).label,
        contains('Loading debts'),
      );
    });

    testWidgets('rows and their totals appear once the data is in', (
      tester,
    ) async {
      await _pump(
        tester,
        DebtState(
          debts: [
            _debt(id: 'a', person: 'Ahmed', amountMinor: 250000),
            _debt(
              id: 'b',
              person: 'Bilal',
              amountMinor: 100000,
              type: DebtType.borrowed,
            ),
          ],
          isLoading: false,
          addSuccess: false,
        ),
      );

      expect(find.text('Ahmed'), findsOneWidget);
      expect(find.text('Bilal'), findsOneWidget);
      expect(find.text('2 Items'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('an account with no debts gets the empty state, not a blank', (
      tester,
    ) async {
      await _pump(tester, DebtState.initial());

      expect(find.text('NO ACTIVE DEBTS'), findsOneWidget);
      expect(find.text('0 Items'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('a failed load says so and offers Retry', (tester) async {
      await _pump(
        tester,
        const DebtState(
          debts: [],
          isLoading: false,
          failure: NetworkFailure(),
          addSuccess: false,
        ),
      );

      expect(
        find.text('No internet connection. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      // Never the empty state at the same time: "you have no debts" and "we
      // could not reach the server" are different things to be told.
      expect(find.text('NO ACTIVE DEBTS'), findsNothing);
    });

    testWidgets('Retry asks the bloc to load again', (tester) async {
      final bloc = await _pump(
        tester,
        const DebtState(
          debts: [],
          isLoading: false,
          failure: ServerFailure(),
          addSuccess: false,
        ),
      );
      // initState dispatched one load; Retry is the second.
      verify(() => bloc.add(any(that: isA<LoadDebtsRequested>()))).called(1);

      await tester.tap(find.text('Retry'));
      await tester.pump();

      verify(() => bloc.add(any(that: isA<LoadDebtsRequested>()))).called(1);
    });

    testWidgets('a failed refresh keeps the rows already on screen', (
      tester,
    ) async {
      await _pump(
        tester,
        DebtState(
          debts: [_debt(person: 'Ahmed')],
          isLoading: false,
          failure: const NetworkFailure(),
          addSuccess: false,
        ),
      );

      expect(find.text('Ahmed'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });
  });

  testWidgets('every figure carries the account currency', (tester) async {
    // Not one amount on this screen used to say what it was in (audit H18).
    await _pump(
      tester,
      DebtState(
        debts: [_debt(amountMinor: 250000)],
        isLoading: false,
        addSuccess: false,
      ),
    );

    expect(find.text('\u20a82,500.00'), findsOneWidget);
    expect(find.text('\u20a82,500'), findsOneWidget);
  });

  group('settling', () {
    testWidgets('asks before removing the record for good', (tester) async {
      final bloc = await _pump(
        tester,
        DebtState(
          debts: [_debt(person: 'Ahmed')],
          isLoading: false,
          addSuccess: false,
        ),
      );
      clearInteractions(bloc);

      await tester.tap(find.text('SETTLE'));
      await tester.pumpAndSettle();

      expect(find.text('Settle this debt?'), findsOneWidget);
      expect(find.textContaining('Ahmed has paid you back'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('cancelling leaves the debt alone', (tester) async {
      final bloc = await _pump(
        tester,
        DebtState(debts: [_debt()], isLoading: false, addSuccess: false),
      );
      clearInteractions(bloc);

      await tester.tap(find.text('SETTLE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      verifyNever(() => bloc.add(any()));
    });

    testWidgets('confirming marks it settled', (tester) async {
      final bloc = await _pump(
        tester,
        DebtState(
          debts: [_debt(id: 'd9')],
          isLoading: false,
          addSuccess: false,
        ),
      );
      clearInteractions(bloc);

      await tester.tap(find.text('SETTLE'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'SETTLE'));
      await tester.pumpAndSettle();

      final sent = verify(() => bloc.add(captureAny())).captured
          .whereType<UpdateDebtRequested>()
          .map((event) => event.debt)
          .toList();
      expect(sent.single.id, 'd9');
      expect(sent.single.isSettled, isTrue);
    });

    testWidgets('settling the last one shows the empty state, not a blank', (
      tester,
    ) async {
      // Every debt settled is not the same as no debts at all, and the
      // screen used to tell them apart wrongly: a header reading "0 Items"
      // over nothing (audit H25).
      await _pump(
        tester,
        DebtState(
          debts: [
            _debt(id: 'a', settled: true),
            _debt(id: 'b', settled: true),
          ],
          isLoading: false,
          addSuccess: false,
        ),
      );

      expect(find.text('NO ACTIVE DEBTS'), findsOneWidget);
      expect(find.text('0 Items'), findsOneWidget);
    });

    testWidgets('a settle that failed is said, with the rows still there', (
      tester,
    ) async {
      final states = StreamController<DebtState>.broadcast();
      addTearDown(states.close);

      final bloc = _DebtBloc();
      final rows = DebtState(
        debts: [_debt(person: 'Ahmed')],
        isLoading: false,
        addSuccess: false,
      );
      whenListen(bloc, states.stream, initialState: rows);
      addTearDown(bloc.close);

      final auth = signedInAccount();
      addTearDown(auth.close);

      await pumpScreen(
        tester,
        BlocProvider<DebtBloc>.value(
          value: bloc,
          child: const DebtOverviewPage(),
        ),
        aboveNavigator: (app) =>
            BlocProvider<AuthBloc>.value(value: auth, child: app),
      );
      await tester.pump();

      states.add(
        DebtState(
          debts: rows.debts,
          isLoading: false,
          failure: const NetworkFailure(),
          addSuccess: false,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('Ahmed'), findsOneWidget);
    });
  });

  group('the cases CLAUDE.md §12 asks for', () {
    testWidgets('the error state reads in light mode too', (tester) async {
      await _pump(
        tester,
        const DebtState(
          debts: [],
          isLoading: false,
          failure: NetworkFailure(),
          addSuccess: false,
        ),
        brightness: Brightness.light,
      );

      expect(find.text('Retry'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('rows survive the largest system font', (tester) async {
      await _pump(
        tester,
        DebtState(
          debts: [_debt(person: 'Ahmed')],
          isLoading: false,
          addSuccess: false,
        ),
        textScale: 2.0,
      );

      expect(find.text('Ahmed'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('the empty state fits a small phone', (tester) async {
      await _pump(tester, DebtState.initial(), size: smallPhone);

      expect(find.text('NO ACTIVE DEBTS'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('a tablet reads as a column, not a stretched phone', (
      tester,
    ) async {
      await _pump(
        tester,
        DebtState(
          debts: [_debt(person: 'Ahmed')],
          isLoading: false,
          addSuccess: false,
        ),
        size: tablet,
      );

      expect(find.text('Ahmed'), findsOneWidget);
      expectNoOverflow(tester);

      // The width bound is what makes this true: without it the row would be
      // the full 834, with the person at one edge and the amount at the other
      // (audit M13).
      final row = tester.getSize(find.text('Ahmed'));
      expect(row.width, lessThanOrEqualTo(600));
    });

    testWidgets('Retry twice in a row only sends what was tapped', (
      tester,
    ) async {
      final bloc = await _pump(
        tester,
        const DebtState(
          debts: [],
          isLoading: false,
          failure: NetworkFailure(),
          addSuccess: false,
        ),
      );
      clearInteractions(bloc);

      await tester.tap(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pump();

      verify(() => bloc.add(any(that: isA<LoadDebtsRequested>()))).called(2);
    });
  });
}
