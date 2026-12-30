// Audit reference: AUDIT_REPORT.md — H11 (the screen called
// ReceiptRepository from its own initState), H8 (no widget test) and
// CLAUDE.md §11.
//
// Two of these cover what the screen shipped with: a "PAYMENT METHOD: CASH"
// row written into the widget although a receipt carries no payment method —
// a made-up fact about someone's own money — and a details row whose text
// overflowed as soon as the category was long or the system font large.
import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/domain/entities/receipt.dart';
import 'package:penny/domain/repositories/receipt_repository.dart';
import 'package:penny/presentation/bloc/receipt/receipt_bloc.dart';
import 'package:penny/presentation/bloc/receipt/receipt_detail_cubit.dart';
import 'package:penny/presentation/bloc/receipt/receipt_event.dart';
import 'package:penny/presentation/bloc/receipt/receipt_state.dart';
import 'package:penny/presentation/pages/receipts/receipt_detail_page.dart';

import '../../../support/pump_screen.dart';
import '../../../support/account.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';

class _DetailCubit extends MockCubit<ReceiptDetailState>
    implements ReceiptDetailCubit {}

class _ReceiptBloc extends MockBloc<ReceiptEvent, ReceiptState>
    implements ReceiptBloc {}

class _Receipts extends Mock implements ReceiptRepository {}

final _receipt = ReceiptEntity(
  id: 'r1',
  imagePath: 'receipts/images/abc.jpg',
  merchantName: 'Imtiaz',
  amountMinor: 125050,
  category: 'Groceries',
  dateTime: DateTime.utc(2026, 12, 24, 9, 30),
);

void main() {
  late _DetailCubit detail;
  late _ReceiptBloc receipts;
  late _Receipts repository;

  setUpAll(() => registerFallbackValue(DeleteReceiptRequested(_receipt)));

  setUp(() {
    detail = _DetailCubit();
    receipts = _ReceiptBloc();
    repository = _Receipts();
    when(() => receipts.state).thenReturn(ReceiptInitial());
    when(() => detail.load()).thenAnswer((_) async {});
    // The photo never arrives in a test. The screen has to stand up anyway.
    when(
      () => repository.readReceiptImage(any()),
    ).thenAnswer((_) async => const Err(NetworkFailure()));
  });

  Future<void> pump(
    WidgetTester tester,
    ReceiptDetailState state, {
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    when(() => detail.state).thenReturn(state);

    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<ReceiptDetailCubit>.value(value: detail),
          BlocProvider<ReceiptBloc>.value(value: receipts),
          RepositoryProvider<ReceiptRepository>.value(value: repository),
          // Every amount is labelled with the account's own currency
          // (audit H18).
          BlocProvider<AuthBloc>.value(value: signedInAccount()),
        ],
        child: const ReceiptDetailScreen(),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
    );
    await tester.pump();
  }

  testWidgets('while it loads, a spinner and nothing else', (tester) async {
    await pump(tester, const ReceiptDetailState());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('IMTIAZ'), findsNothing);
    expectNoOverflow(tester);
  });

  testWidgets('the receipt shows what it actually says', (tester) async {
    await pump(tester, ReceiptDetailState(isLoading: false, receipt: _receipt));

    expect(find.text('IMTIAZ'), findsOneWidget);
    expect(find.text('₨1,250.50'), findsOneWidget);
    expect(find.text('GROCERIES'), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('and nothing it does not: no invented payment method', (
    tester,
  ) async {
    await pump(tester, ReceiptDetailState(isLoading: false, receipt: _receipt));

    // A receipt entity has no payment-method field, so the screen used to
    // tell every person their card payment was cash.
    expect(find.text('PAYMENT METHOD'), findsNothing);
    expect(find.text('CASH'), findsNothing);
  });

  testWidgets('a receipt that is gone offers no Retry', (tester) async {
    await pump(
      tester,
      const ReceiptDetailState(isLoading: false, isMissing: true),
    );

    expect(find.text('That receipt is no longer here.'), findsOneWidget);
    // Asking again cannot bring it back.
    expect(find.text('Retry'), findsNothing);
    expectNoOverflow(tester);
  });

  testWidgets('a failed read does, and the tap asks again', (tester) async {
    await pump(
      tester,
      const ReceiptDetailState(isLoading: false, failure: NetworkFailure()),
    );

    expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();

    verify(() => detail.load()).called(1);
  });

  testWidgets('Delete asks first, and Cancel means cancel', (tester) async {
    await pump(tester, ReceiptDetailState(isLoading: false, receipt: _receipt));

    await tester.tap(find.byTooltip('Delete this receipt'));
    await tester.pumpAndSettle();
    expect(find.text('Delete receipt?'), findsOneWidget);

    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();

    verifyNever(() => receipts.add(any()));
    expect(find.text('IMTIAZ'), findsOneWidget);
  });

  testWidgets('confirming deletes it once and leaves', (tester) async {
    await pump(tester, ReceiptDetailState(isLoading: false, receipt: _receipt));

    await tester.tap(find.byTooltip('Delete this receipt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DELETE'));
    await tester.pumpAndSettle();

    // Once, and with this receipt. The dialog used to pop twice by hand,
    // which on a deep link popped the screen under it as well.
    final sent = verify(() => receipts.add(captureAny())).captured;
    expect(sent, hasLength(1));
    expect((sent.single as DeleteReceiptRequested).receipt.id, 'r1');
  });

  testWidgets('a long category at a large font does not overflow', (
    tester,
  ) async {
    await pump(
      tester,
      ReceiptDetailState(
        isLoading: false,
        receipt: ReceiptEntity(
          id: 'r2',
          imagePath: 'receipts/images/abc.jpg',
          merchantName: 'Al-Fatah Superstore Gulberg',
          amountMinor: 999999,
          category: 'Household and cleaning supplies',
          dateTime: DateTime.utc(2026, 12, 24, 9, 30),
        ),
      ),
      textScale: 2.0,
      size: smallPhone,
    );

    expectNoOverflow(tester);
  });

  testWidgets('it reads in light mode too', (tester) async {
    await pump(
      tester,
      ReceiptDetailState(isLoading: false, receipt: _receipt),
      brightness: Brightness.light,
    );

    expect(find.text('IMTIAZ'), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('the photo is read through the repository, not a URL', (
    tester,
  ) async {
    await pump(tester, ReceiptDetailState(isLoading: false, receipt: _receipt));

    // The access token stays with the HTTP client's interceptor
    // (CLAUDE.md §4), and a photo that cannot be fetched leaves the amount
    // and the merchant on screen (audit H2).
    verify(
      () => repository.readReceiptImage('receipts/images/abc.jpg'),
    ).called(1);
    expect(find.bySemanticsLabel('Receipt photo unavailable'), findsOneWidget);
    expect(find.text('₨1,250.50'), findsOneWidget);
  });

  testWidgets('a photo that does arrive is drawn', (tester) async {
    when(
      () => repository.readReceiptImage(any()),
    ).thenAnswer((_) async => Ok(Uint8List.fromList(_onePixelPng)));

    await pump(tester, ReceiptDetailState(isLoading: false, receipt: _receipt));
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
  });
}

/// A 1×1 transparent PNG, so `Image.memory` has something it can decode.
const List<int> _onePixelPng = [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];
