// Audit reference: AUDIT_REPORT.md — H8 (screens without widget tests), H11,
// and CLAUDE.md §5 / never-ignore rule 10 (no raw maps above the data layer).
//
// The first group covers the fault this screen shipped with: the reading was
// a Map<String, dynamic> read with keys the API does not send, so every
// message reviewed as "Unknown Merchant", nothing, and today's date.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/entities/parsed_sms.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/forwarded_sms/parse_sms_cubit.dart';
import 'package:penny/presentation/bloc/forwarded_sms/parse_sms_state.dart';
import 'package:penny/presentation/pages/sms/add_sms_transaction_page.dart';

import '../../../support/pump_screen.dart';
import '../../../support/account.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';

class _ParseCubit extends MockCubit<ParseSmsState> implements ParseSmsCubit {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

final _parsed = ParsedSms(
  merchant: 'Imtiaz',
  category: 'Groceries',
  amountMinor: 125050,
  dateTime: DateTime.utc(2026, 12, 24),
  isIncome: false,
);

CategoryEntity _category(String name) => CategoryEntity(
  id: name.toLowerCase(),
  name: name,
  iconCodePoint: '0xe586',
  colorHex: '0xFF4CAF50',
  type: CategoryType.expense,
);

void main() {
  late _ParseCubit parse;
  late _CategoryBloc categories;

  setUpAll(() => registerFallbackValue(LoadCategoriesRequested()));

  setUp(() {
    parse = _ParseCubit();
    categories = _CategoryBloc();
    when(() => parse.state).thenReturn(const ParseSmsState());
    when(() => parse.parse(any())).thenAnswer((_) async {});
    when(() => parse.reset()).thenReturn(null);
    when(() => categories.state).thenReturn(
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [_category('Groceries'), _category('Fuel')],
      ),
    );
  });

  tearDown(() async {
    await parse.close();
    await categories.close();
  });

  Future<void> pumpSms(
    WidgetTester tester, {
    String? prefill,
    double textScale = 1.0,
    Size size = phone,
  }) async {
    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<ParseSmsCubit>.value(value: parse),
          BlocProvider<CategoryBloc>.value(value: categories),
          // Every amount is labelled with the account's own currency
          // (audit H18).
          BlocProvider<AuthBloc>.value(value: signedInAccount()),
        ],
        child: AddSmsTransactionView(prefillText: prefill),
      ),
      textScale: textScale,
      size: size,
    );
    await tester.pump();
  }

  void inReview() => when(
    () => parse.state,
  ).thenReturn(ParseSmsState(stage: ParseSmsStage.review, parsed: _parsed));

  group('the reading it shows', () {
    testWidgets('names the merchant the server actually sent', (tester) async {
      inReview();

      await pumpSms(tester);

      // It used to read data['merchantName'], which the API does not send, so
      // this was "Unknown Merchant" for every message.
      expect(find.text('Imtiaz'), findsOneWidget);
      expect(find.text('Unknown Merchant'), findsNothing);
    });

    testWidgets('shows the amount in rupees, not a hundred times it', (
      tester,
    ) async {
      inReview();

      await pumpSms(tester);

      // 125050 paise. The old code read data['amount'] (null) and ran it
      // through Money.fromMajor, so the field showed nothing at all; with the
      // right key it would have shown 12,505,000.
      expect(find.text('1250.50'), findsOneWidget);
    });

    testWidgets('keeps the date off the message, not today', (tester) async {
      inReview();

      await pumpSms(tester);

      expect(find.textContaining('24 Dec'), findsOneWidget);
    });

    testWidgets('pre-selects the category the server matched', (tester) async {
      inReview();

      await pumpSms(tester);

      expect(find.text('Groceries'), findsWidgets);
    });
  });

  group('pasting', () {
    testWidgets('a prefill from the share sheet is in the box', (tester) async {
      await pumpSms(tester, prefill: 'HBL: Rs. 2,500 debited');

      expect(find.text('HBL: Rs. 2,500 debited'), findsOneWidget);
    });

    testWidgets('Parse sends the pasted text', (tester) async {
      await pumpSms(tester, prefill: 'HBL: Rs. 2,500 debited');

      await tester.tap(find.text('Parse Message'));
      await tester.pump();

      verify(() => parse.parse('HBL: Rs. 2,500 debited')).called(1);
    });

    testWidgets('the button is a spinner and dead while a read is running', (
      tester,
    ) async {
      when(
        () => parse.state,
      ).thenReturn(const ParseSmsState(stage: ParseSmsStage.working));

      await pumpSms(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
    });
  });

  group('what it says went wrong', () {
    testWidgets('an advert is explained, not reported as an error', (
      tester,
    ) async {
      when(() => parse.state).thenReturn(
        const ParseSmsState(stage: ParseSmsStage.failed, notATransaction: true),
      );

      await pumpSms(tester);

      expect(
        find.textContaining("doesn't look like a transaction"),
        findsOneWidget,
      );
    });

    testWidgets('a failure shows its short message and keeps the text', (
      tester,
    ) async {
      when(() => parse.state).thenReturn(
        const ParseSmsState(
          stage: ParseSmsStage.failed,
          failure: NetworkFailure(),
        ),
      );

      await pumpSms(tester, prefill: 'HBL: Rs. 2,500 debited');

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      // The text the user pasted survives the failure, so they can try again
      // without pasting it twice.
      expect(find.text('HBL: Rs. 2,500 debited'), findsOneWidget);
    });
  });

  group('confirming', () {
    testWidgets('a blank amount is refused rather than saved as zero', (
      tester,
    ) async {
      inReview();

      await pumpSms(tester);
      await tester.enterText(find.widgetWithText(TextField, '1250.50'), '');
      await tester.pump();

      final confirm = find.text('Confirm & Save');
      await tester.ensureVisible(confirm);
      await tester.pump();
      await tester.tap(confirm);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('required'), findsOneWidget);
    });

    testWidgets('Back returns to the text box', (tester) async {
      inReview();

      await pumpSms(tester);
      final back = find.text('Back');
      await tester.ensureVisible(back);
      await tester.pump();
      await tester.tap(back);
      await tester.pump();

      verify(() => parse.reset()).called(1);
    });
  });

  group('the category picker', () {
    testWidgets('says the list is loading rather than showing nothing', (
      tester,
    ) async {
      inReview();
      when(
        () => categories.state,
      ).thenReturn(const CategoryState(status: CategoryStatus.loading));

      await pumpSms(tester);

      expect(find.textContaining('Loading your categories'), findsOneWidget);
    });

    testWidgets('offers Retry when the list fails', (tester) async {
      inReview();
      when(() => categories.state).thenReturn(
        const CategoryState(
          status: CategoryStatus.error,
          failure: NetworkFailure(),
        ),
      );

      await pumpSms(tester);
      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();

      verify(() => categories.add(any())).called(1);
    });
  });

  group('accessibility and layout', () {
    testWidgets('pasting fits a small phone at twice the font size', (
      tester,
    ) async {
      await pumpSms(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('review fits a small phone at twice the font size', (
      tester,
    ) async {
      inReview();

      await pumpSms(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });
  });
}
