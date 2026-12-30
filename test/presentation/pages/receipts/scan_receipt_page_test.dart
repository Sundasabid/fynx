// Audit reference: AUDIT_REPORT.md — H8 (screens without widget tests), M9
// (ScanReceiptPage was 614 lines), H11 and CLAUDE.md never-ignore rules 3
// and 4.
//
// Three of these cover faults the screen shipped with: a category list that
// rendered nothing at all while it loaded or after it failed, an amount field
// seeded with a decimal that a digits-only keyboard could not restore, and a
// pulsing glow that kept animating through every stage after the one it
// belonged to.
import 'dart:ui' show Tristate;

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/entities/scanned_receipt.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/receipt/scan_receipt_cubit.dart';
import 'package:penny/presentation/bloc/receipt/scan_receipt_state.dart';
import 'package:penny/presentation/pages/receipts/scan_receipt_view.dart';
import 'package:penny/presentation/pages/receipts/widgets/scan_review_form.dart';
import 'package:penny/presentation/pages/receipts/widgets/scan_stage_views.dart';

import '../../../support/pump_screen.dart';
import '../../../support/account.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';

class _ScanCubit extends MockCubit<ScanReceiptState>
    implements ScanReceiptCubit {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

final _scanned = ScannedReceipt(
  imageReference: 'receipts/images/abc.jpg',
  merchant: 'Imtiaz',
  category: 'Groceries',
  amountMinor: 123450,
  dateTime: DateTime(2026, 12, 24),
);

CategoryEntity _category(String name) => CategoryEntity(
  id: name.toLowerCase(),
  name: name,
  iconCodePoint: '0xe586',
  colorHex: '0xFF4CAF50',
  type: CategoryType.expense,
);

void main() {
  late _ScanCubit scan;
  late _CategoryBloc categories;

  setUpAll(() => registerFallbackValue(LoadCategoriesRequested()));

  setUp(() {
    scan = _ScanCubit();
    categories = _CategoryBloc();
    when(() => scan.state).thenReturn(const ScanReceiptState());
    when(() => scan.scan()).thenAnswer((_) async {});
    when(() => categories.state).thenReturn(
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [_category('Groceries'), _category('Fuel')],
      ),
    );
  });

  tearDown(() async {
    await scan.close();
    await categories.close();
  });

  Future<void> pumpScan(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
    bool noAnimations = false,
  }) async {
    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<ScanReceiptCubit>.value(value: scan),
          BlocProvider<CategoryBloc>.value(value: categories),
          // Every amount is labelled with the account's own currency
          // (audit H18).
          BlocProvider<AuthBloc>.value(value: signedInAccount()),
        ],
        // The page above the view builds the real cubit from the repository,
        // which is the one thing a test cannot drive; the view is.
        child: const ScanReceiptView(),
      ),
      textScale: textScale,
      size: size,
      disableAnimations: noAnimations,
    );
    await tester.pump();
  }

  group('the four stages', () {
    testWidgets('idle offers the camera and nothing else', (tester) async {
      await pumpScan(tester);

      expect(find.byType(ScanIdleView), findsOneWidget);
      expect(find.text('SNAP RECEIPT'), findsOneWidget);
      expect(find.byType(ScanReviewForm), findsNothing);
    });

    testWidgets('working says what it is doing', (tester) async {
      when(() => scan.state).thenReturn(
        const ScanReceiptState(
          stage: ScanStage.working,
          localImagePath: '/tmp/shot.jpg',
        ),
      );

      await pumpScan(tester);

      expect(find.byType(ScanProcessingView), findsOneWidget);
      expect(find.text('FYNX IS READING...'), findsOneWidget);
    });

    testWidgets('a failure shows its short message and a way back', (
      tester,
    ) async {
      when(() => scan.state).thenReturn(
        const ScanReceiptState(
          stage: ScanStage.failed,
          failure: NetworkFailure(),
        ),
      );

      await pumpScan(tester);

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('TRY AGAIN'), findsOneWidget);
    });

    testWidgets('Try Again asks for another scan', (tester) async {
      when(() => scan.state).thenReturn(
        const ScanReceiptState(
          stage: ScanStage.failed,
          failure: NetworkFailure(),
        ),
      );

      await pumpScan(tester);
      await tester.tap(find.text('TRY AGAIN'));
      await tester.pump();

      verify(() => scan.scan()).called(1);
    });

    testWidgets('review shows the reading, filled in', (tester) async {
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester);

      expect(find.text('REVIEW SCAN'), findsOneWidget);
      expect(find.text('Imtiaz'), findsOneWidget);
      // 123450 paise, as the amount field will accept it back.
      expect(find.text('1234.50'), findsOneWidget);
    });
  });

  group('the amount field', () {
    testWidgets('accepts a decimal point back after it is deleted', (
      tester,
    ) async {
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester);

      final amount = find.widgetWithText(TextField, '1234.50');
      final field = tester.widget<TextField>(amount);

      // It used to be TextInputType.number with no formatter: delete the
      // point and the keyboard gave no way to type it again, so the digits
      // left read as a hundred times the amount.
      expect(
        field.keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );
      expect(field.inputFormatters, isNotNull);

      await tester.enterText(amount, '99.95');
      await tester.pump();
      expect(find.text('99.95'), findsOneWidget);
    });

    testWidgets('a blank amount is refused rather than logged as zero', (
      tester,
    ) async {
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester);
      await tester.enterText(find.widgetWithText(TextField, '1234.50'), '');
      await tester.pump();

      // A SingleChildScrollView builds all of its children, so the button is
      // in the tree whether or not it is on screen; ensureVisible brings it
      // into view without needing to know which scrollable it sits in.
      final confirm = find.text('CONFIRM & LOG');
      await tester.ensureVisible(confirm);
      await tester.pump();
      await tester.tap(confirm);
      // The toast is an overlay entry, so it is not in the tree until the
      // frame after the tap.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('valid amount'), findsOneWidget);
    });
  });

  group('the category chips', () {
    testWidgets('say the list is loading rather than showing nothing', (
      tester,
    ) async {
      when(
        () => categories.state,
      ).thenReturn(const CategoryState(status: CategoryStatus.loading));
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester);

      // An empty Wrap used to be all three of these cases.
      expect(find.textContaining('Loading your categories'), findsOneWidget);
    });

    testWidgets('offer Retry when the list fails', (tester) async {
      when(() => categories.state).thenReturn(
        const CategoryState(
          status: CategoryStatus.error,
          failure: NetworkFailure(),
        ),
      );
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      verify(() => categories.add(any())).called(1);
    });

    testWidgets('an account with no categories is told so', (tester) async {
      when(
        () => categories.state,
      ).thenReturn(const CategoryState(status: CategoryStatus.loaded));
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester);

      expect(find.textContaining('no categories yet'), findsOneWidget);
    });

    testWidgets('are tall enough to tap and say which is chosen', (
      tester,
    ) async {
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester);

      final chip = find.ancestor(
        of: find.text('Groceries'),
        matching: find.byType(InkWell),
      );
      // A GestureDetector round a padded Container was about 38 tall, with no
      // spoken role at all (CLAUDE.md §11).
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(48));

      final chosen = tester.getSemantics(find.text('Groceries'));
      final other = tester.getSemantics(find.text('Fuel'));
      expect(chosen.flagsCollection.isButton, isTrue);
      expect(chosen.flagsCollection.isSelected, Tristate.isTrue);
      expect(other.flagsCollection.isSelected, isNot(Tristate.isTrue));
    });
  });

  group('animation', () {
    testWidgets('the pulse stops when the system asks for no animation', (
      tester,
    ) async {
      when(() => scan.state).thenReturn(
        const ScanReceiptState(
          stage: ScanStage.working,
          localImagePath: '/tmp/shot.jpg',
        ),
      );

      await pumpScan(tester, noAnimations: true);

      // pumpAndSettle never returns while something is repeating, which is
      // what this is really checking.
      await tester.pumpAndSettle();
      expect(find.byType(ScanProcessingView), findsOneWidget);
    });
  });

  group('accessibility and layout', () {
    testWidgets('idle fits a small phone at twice the font size', (
      tester,
    ) async {
      await pumpScan(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('review fits a small phone at twice the font size', (
      tester,
    ) async {
      when(() => scan.state).thenReturn(
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      );

      await pumpScan(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });
  });
}
