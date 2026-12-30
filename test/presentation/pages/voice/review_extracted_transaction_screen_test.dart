// Audit reference: AUDIT_REPORT.md — H23 (a notes box that threw away what
// was typed in it, a save that said nothing when it failed, and a date the
// extraction could put in the future, which crashed the picker), M9 and H8.
//
// This is the screen that writes a spoken guess into someone's ledger, so
// every way it can refuse, fail or mislead is worth a test.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/data/models/voice/extracted_transaction.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/pages/voice/review_extracted_transaction_screen.dart';
import 'package:penny/presentation/pages/voice/widgets/review_date_field.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

CategoryEntity _category(String name) => CategoryEntity(
  id: name,
  name: name,
  iconCodePoint: '0xe586',
  colorHex: '0xFF4CAF50',
  type: CategoryType.expense,
);

ExtractedTransaction _heard({
  int amountMinor = 115050,
  String? merchant = 'Imtiaz',
  String? categoryGuess = 'Groceries',
  String? paymentMethodGuess = 'cash',
  DateTime? dateTime,
  double confidence = 0.9,
  bool isIncome = false,
  String transcript = 'spent eleven fifty at Imtiaz',
}) => ExtractedTransaction(
  transcript: transcript,
  amountMinor: amountMinor,
  isIncome: isIncome,
  confidence: confidence,
  merchant: merchant,
  categoryGuess: categoryGuess,
  paymentMethodGuess: paymentMethodGuess,
  dateTime: dateTime,
);

void main() {
  late _TransactionBloc transactions;
  late StreamController<TransactionState> states;

  final idle = TransactionState.initial();

  setUpAll(() {
    registerFallbackValue(LoadTransactionsRequested());
  });

  setUp(() {
    transactions = _TransactionBloc();
    states = StreamController<TransactionState>.broadcast();
    whenListen(transactions, states.stream, initialState: idle);
  });

  tearDown(() async {
    await states.close();
  });

  Widget wrap(
    Widget child, {
    List<String> categories = const ['Groceries', 'Transport'],
  }) {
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

    return MultiBlocProvider(
      providers: [
        BlocProvider<TransactionBloc>.value(value: transactions),
        BlocProvider<CategoryBloc>.value(value: categoryBloc),
      ],
      child: child,
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    ExtractedTransaction? extracted,
    List<String> categories = const ['Groceries', 'Transport'],
    double textScale = 1.0,
    // Tall enough that the whole form is laid out: a ListView builds only
    // what is on screen, and these tests tap the save button at the bottom.
    // Layout at real phone sizes is covered on its own, below.
    Size size = const Size(390, 1800),
    Brightness brightness = Brightness.dark,
  }) async {
    final auth = signedInAccount();
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      wrap(
        ReviewExtractedTransactionScreen(extracted: extracted ?? _heard()),
        categories: categories,
      ),
      aboveNavigator: (app) =>
          BlocProvider<AuthBloc>.value(value: auth, child: app),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    await tester.pump();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(ElevatedButton));
    await tester.pump();
    await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
    await tester.pump();
  }

  List<TransactionEntity> written() =>
      verify(() => transactions.add(captureAny())).captured
          .whereType<AddTransactionRequested>()
          .map((event) => event.transaction)
          .toList();

  void expectNothingWritten() => verifyNever(() => transactions.add(any()));

  group('what it opens with', () {
    testWidgets('the amount, the name and what was heard', (tester) async {
      await pump(tester);

      expect(find.text('1150.50'), findsOneWidget);
      expect(find.text('Imtiaz'), findsOneWidget);
      expect(find.text('"spent eleven fifty at Imtiaz"'), findsOneWidget);
    });

    testWidgets('low confidence asks in words, not only in colour', (
      tester,
    ) async {
      await pump(tester, extracted: _heard(confidence: 0.2));

      expect(find.textContaining('please verify'), findsOneWidget);
    });

    testWidgets('a date the model put in the future is pulled back to today', (
      tester,
    ) async {
      final nextWeek = DateTime.now().add(const Duration(days: 7));
      await pump(tester, extracted: _heard(dateTime: nextWeek));

      final today = DateTime.now();
      final expected =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-'
          '${today.day.toString().padLeft(2, '0')}';
      expect(find.text(expected), findsOneWidget);
    });

    testWidgets('the date picker opens rather than asserting', (tester) async {
      await pump(
        tester,
        extracted: _heard(
          dateTime: DateTime.now().add(const Duration(days: 7)),
        ),
      );

      await tester.tap(find.byType(ReviewDateField));
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('refusing', () {
    testWidgets('an amount of nothing is refused, not written as zero', (
      tester,
    ) async {
      await pump(tester, extracted: _heard(amountMinor: 0));

      await tapSave(tester);

      expect(find.text('An amount must be more than zero.'), findsOneWidget);
      expectNothingWritten();
    });

    testWidgets('an empty amount is refused', (tester) async {
      await pump(tester);

      await tester.enterText(find.text('1150.50'), '');
      await tester.pump();
      await tapSave(tester);

      expect(find.text('An amount is required.'), findsOneWidget);
      expectNothingWritten();
    });

    testWidgets('a missing name is refused with a reason', (tester) async {
      await pump(tester, extracted: _heard(merchant: null));

      await tapSave(tester);

      expect(find.text('A name is required.'), findsOneWidget);
      expectNothingWritten();
    });
  });

  group('writing', () {
    testWidgets('sends minor units, the trimmed name and the voice source', (
      tester,
    ) async {
      await pump(tester);

      await tapSave(tester);

      final sent = written().single;
      expect(sent.amountMinor, 115050);
      expect(sent.merchant, 'Imtiaz');
      expect(sent.category, 'Groceries');
      expect(sent.paymentMethod, 'Cash');
      expect(sent.isIncome, isFalse);
      expect(sent.source, TransactionSource.voice);
      expect(sent.voiceRecordId, isNotNull);
    });

    testWidgets('two quick taps write one transaction, not two', (
      tester,
    ) async {
      await pump(tester);

      await tapSave(tester);
      await tapSave(tester);

      expect(written(), hasLength(1));
    });

    testWidgets('a failed write is said, and the button comes back', (
      tester,
    ) async {
      await pump(tester);

      await tapSave(tester);
      expect(find.text('Save Transaction'), findsNothing);

      states.add(idle.copyWith(failure: const NetworkFailure()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('Save Transaction'), findsOneWidget);
    });

    testWidgets('a write that worked moves on to the history', (tester) async {
      // Its own app, because this is the one case that needs a real router:
      // the screen leaves with `context.go`.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 1800);
      addTearDown(tester.view.reset);

      final auth = signedInAccount();
      addTearDown(auth.close);

      final router = GoRouter(
        initialLocation: '/review',
        routes: [
          GoRoute(
            path: '/review',
            builder: (_, _) =>
                ReviewExtractedTransactionScreen(extracted: _heard()),
          ),
          GoRoute(
            path: Routes.history,
            builder: (_, _) => const Scaffold(body: Text('History screen')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: auth,
          child: wrap(MaterialApp.router(routerConfig: router)),
        ),
      );
      await tester.pump();

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      states.add(idle.copyWith(addSuccess: true));
      await tester.pumpAndSettle();

      expect(find.text('History screen'), findsOneWidget);
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(tester, textScale: 2.0, size: smallPhone);
      await tester.pump();

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      await pump(tester, brightness: Brightness.light, size: phone);
      await tester.pump();

      expectNoOverflow(tester);
    });
  });
}
