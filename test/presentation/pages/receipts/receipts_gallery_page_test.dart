// Audit reference: AUDIT_REPORT.md — H17 (the header stated loaded pages as
// lifetime figures), M9 (523-line screen) and H8 (no widget test), plus
// CLAUDE.md §1 on decoding an image at the size it is drawn.
import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/domain/entities/receipt.dart';
import 'package:penny/domain/repositories/receipt_repository.dart';
import 'package:penny/presentation/bloc/receipt/receipt_bloc.dart';
import 'package:penny/presentation/bloc/receipt/receipt_event.dart';
import 'package:penny/presentation/bloc/receipt/receipt_state.dart';
import 'package:penny/presentation/pages/receipts/receipts_gallery_page.dart';
import 'package:penny/presentation/pages/receipts/widgets/receipt_card.dart';

import '../../../support/pump_screen.dart';
import '../../../support/account.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';

class _ReceiptBloc extends MockBloc<ReceiptEvent, ReceiptState>
    implements ReceiptBloc {}

class _Receipts extends Mock implements ReceiptRepository {}

ReceiptEntity receipt({
  required String id,
  int amountMinor = 125050,
  String merchant = 'Imtiaz',
}) => ReceiptEntity(
  id: id,
  imagePath: 'receipts/images/$id.jpg',
  merchantName: merchant,
  amountMinor: amountMinor,
  category: 'Groceries',
  dateTime: DateTime.utc(2026, 12, 24, 9, 30),
);

void main() {
  late _ReceiptBloc receipts;
  late _Receipts repository;

  setUpAll(() => registerFallbackValue(PageRequest()));

  setUp(() {
    receipts = _ReceiptBloc();
    repository = _Receipts();
    when(() => receipts.state).thenReturn(ReceiptInitial());
    // No photo ever arrives in a test. The grid has to stand up anyway.
    when(
      () => repository.readReceiptImage(any()),
    ).thenAnswer((_) async => const Err(NetworkFailure()));
  });

  void serves(PageResult<ReceiptEntity> page) {
    when(
      () => repository.getReceiptPage(any()),
    ).thenAnswer((_) async => Ok(page));
  }

  /// A full page with more behind it.
  ///
  /// Deliberately twenty: [PaginatedListView] asks for the next page a few
  /// rows before the end, so a short page carrying a cursor fetches again at
  /// once and the header's count moves while the test reads it. A real page
  /// is this long, and only the visible tiles are built.
  PageResult<ReceiptEntity> firstOfMany({int amountMinor = 100000}) =>
      PageResult(
        items: [
          for (var i = 0; i < 20; i++)
            receipt(id: 'r$i', amountMinor: amountMinor),
        ],
        nextCursor: 'more',
      );

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<ReceiptBloc>.value(value: receipts),
          RepositoryProvider<ReceiptRepository>.value(value: repository),
          // Every amount is labelled with the account's own currency
          // (audit H18).
          BlocProvider<AuthBloc>.value(value: signedInAccount()),
        ],
        child: const ReceiptsGalleryPage(),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
    );
    await tester.pump();
    await tester.pump();
  }

  group('the figures in the header', () {
    testWidgets('are marked as a partial count while pages remain', (
      tester,
    ) async {
      serves(firstOfMany());

      await pump(tester);

      expect(find.text('Receipts loaded'), findsOneWidget);
      expect(find.text('20+'), findsOneWidget);
      expect(find.text('Spend loaded'), findsOneWidget);
      expect(find.text('₨20,000.00+'), findsOneWidget);
      // The old header called this the total spend outright.
      expect(find.text('Total Spend'), findsNothing);
    });

    testWidgets('are stated plainly once everything is loaded', (tester) async {
      serves(
        PageResult.last([
          receipt(id: 'a', amountMinor: 100000),
          receipt(id: 'b', amountMinor: 50000),
        ]),
      );

      await pump(tester);

      expect(find.text('Receipts'), findsWidgets); // title and stat
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Total spend'), findsOneWidget);
      expect(find.text('₨1,500.00'), findsOneWidget);
      expect(find.text('2+'), findsNothing);
    });

    testWidgets('spell the partial count out for a screen reader', (
      tester,
    ) async {
      serves(firstOfMany());
      final semantics = tester.ensureSemantics();

      await pump(tester);

      expect(
        find.bySemanticsLabel(
          RegExp('20 receipts loaded so far, with more to load'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('the grid', () {
    testWidgets('lists what a receipt says', (tester) async {
      serves(PageResult.last([receipt(id: 'a', merchant: 'Imtiaz')]));

      await pump(tester);

      expect(find.byType(ReceiptCard), findsOneWidget);
      expect(find.text('Imtiaz'), findsOneWidget);
      // Scoped to the card: with one receipt the header total reads the
      // same, and both are on screen.
      expect(
        find.descendant(
          of: find.byType(ReceiptCard),
          matching: find.text('₨1,250.50'),
        ),
        findsOneWidget,
      );
      expect(find.text('GROCERIES'), findsOneWidget);
    });

    testWidgets('says so when there is nothing yet', (tester) async {
      serves(const PageResult.empty());

      await pump(tester);

      expect(find.text('Snap your receipts'), findsOneWidget);
      expect(find.text('Scan Now'), findsOneWidget);
      expect(find.byType(ReceiptCard), findsNothing);
      // No stats card over an empty gallery.
      expect(find.text('Total spend'), findsNothing);
    });

    testWidgets('keeps its footing when a page cannot be fetched', (
      tester,
    ) async {
      when(
        () => repository.getReceiptPage(any()),
      ).thenAnswer((_) async => const Err(NetworkFailure()));

      await pump(tester);

      expect(find.byType(ReceiptCard), findsNothing);
      expect(find.textContaining('internet'), findsWidgets);
      expectNoOverflow(tester);
    });

    testWidgets('decodes a photo at the size the tile draws it', (
      tester,
    ) async {
      when(
        () => repository.readReceiptImage(any()),
      ).thenAnswer((_) async => Ok(_onePixelPng));
      serves(PageResult.last([receipt(id: 'a')]));

      await pump(tester);
      await tester.pump();

      final image = tester.widget<Image>(find.byType(Image).first);
      // A phone photo is ~3000 px wide; a tile on this surface is under 200.
      expect(image.width, isNull);
      final resized = image.image as dynamic;
      expect(resized.width, isNotNull);
      expect(resized.width, lessThan(400));
      expect(resized.width, greaterThan(0));
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      serves(firstOfMany(amountMinor: 98765432));

      await pump(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('fits an empty gallery on a small phone at a large font', (
      tester,
    ) async {
      serves(const PageResult.empty());

      await pump(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      serves(PageResult.last([receipt(id: 'a')]));

      await pump(tester, brightness: Brightness.light);

      expectNoOverflow(tester);
    });
  });
}

/// The smallest valid PNG, so `Image.memory` has something real to decode.
final Uint8List _onePixelPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);
