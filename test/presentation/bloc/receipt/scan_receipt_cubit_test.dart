// Audit reference: AUDIT_REPORT.md — H11, plus CLAUDE.md never-ignore rules 3
// and 4 (no repository calls from a widget).
//
// Every one of these used to be untestable: the scan ran from an onPressed
// inside ScanReceiptPage, so checking any of it meant driving a camera
// through a widget test.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/domain/entities/scanned_receipt.dart';
import 'package:penny/domain/repositories/receipt_repository.dart';
import 'package:penny/presentation/bloc/receipt/scan_receipt_cubit.dart';
import 'package:penny/presentation/bloc/receipt/scan_receipt_state.dart';

class _Receipts extends Mock implements ReceiptRepository {}

final _scanned = ScannedReceipt(
  imageReference: 'receipts/images/abc.jpg',
  merchant: 'Imtiaz',
  category: 'Groceries',
  amountMinor: 123450,
  dateTime: DateTime(2026, 12, 24),
);

void main() {
  late _Receipts repository;

  setUp(() {
    repository = _Receipts();
  });

  ScanReceiptCubit build() => ScanReceiptCubit(receiptRepository: repository);

  group('a scan that works', () {
    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'goes idle, working, review',
      setUp: () {
        when(
          () => repository.pickReceiptImage(),
        ).thenAnswer((_) async => const Ok('/tmp/shot.jpg'));
        when(
          () => repository.scanReceipt(any()),
        ).thenAnswer((_) async => Ok(_scanned));
      },
      build: build,
      act: (cubit) => cubit.scan(),
      expect: () => [
        const ScanReceiptState(
          stage: ScanStage.working,
          localImagePath: '/tmp/shot.jpg',
        ),
        ScanReceiptState(
          stage: ScanStage.review,
          localImagePath: '/tmp/shot.jpg',
          scanned: _scanned,
        ),
      ],
    );

    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'reads the photo it just stored, not a second upload of it',
      setUp: () {
        when(
          () => repository.pickReceiptImage(),
        ).thenAnswer((_) async => const Ok('/tmp/shot.jpg'));
        when(
          () => repository.scanReceipt(any()),
        ).thenAnswer((_) async => Ok(_scanned));
      },
      build: build,
      act: (cubit) => cubit.scan(),
      verify: (_) {
        verify(() => repository.pickReceiptImage()).called(1);
        verify(() => repository.scanReceipt('/tmp/shot.jpg')).called(1);
        verifyNoMoreInteractions(repository);
      },
    );
  });

  group('a scan that does not', () {
    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'backing out of the camera is not a failure',
      setUp: () {
        when(
          () => repository.pickReceiptImage(),
        ).thenAnswer((_) async => const Ok(null));
      },
      build: build,
      act: (cubit) => cubit.scan(),
      // Nothing at all: the screen stays exactly as it was.
      expect: () => <ScanReceiptState>[],
      verify: (_) => verifyNever(() => repository.scanReceipt(any())),
    );

    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'an empty path is treated the same way',
      setUp: () {
        when(
          () => repository.pickReceiptImage(),
        ).thenAnswer((_) async => const Ok(''));
      },
      build: build,
      act: (cubit) => cubit.scan(),
      expect: () => <ScanReceiptState>[],
    );

    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'a camera that will not open fails before any upload',
      setUp: () {
        when(() => repository.pickReceiptImage()).thenAnswer(
          (_) async => const Err(
            UnknownFailure(debugDetail: 'camera permission denied'),
          ),
        );
      },
      build: build,
      act: (cubit) => cubit.scan(),
      expect: () => [
        const ScanReceiptState(
          stage: ScanStage.failed,
          failure: UnknownFailure(debugDetail: 'camera permission denied'),
        ),
      ],
      verify: (_) => verifyNever(() => repository.scanReceipt(any())),
    );

    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'a reading that fails keeps the photo and shows the short message',
      setUp: () {
        when(
          () => repository.pickReceiptImage(),
        ).thenAnswer((_) async => const Ok('/tmp/shot.jpg'));
        when(
          () => repository.scanReceipt(any()),
        ).thenAnswer((_) async => const Err(NetworkFailure()));
      },
      build: build,
      act: (cubit) => cubit.scan(),
      expect: () => [
        const ScanReceiptState(
          stage: ScanStage.working,
          localImagePath: '/tmp/shot.jpg',
        ),
        const ScanReceiptState(
          stage: ScanStage.failed,
          localImagePath: '/tmp/shot.jpg',
          failure: NetworkFailure(),
        ),
      ],
      verify: (cubit) =>
          expect(cubit.state.errorMessage, const NetworkFailure().userMessage),
    );
  });

  group('a second tap', () {
    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'cannot start a second scan while one is running',
      setUp: () {
        when(
          () => repository.pickReceiptImage(),
        ).thenAnswer((_) async => const Ok('/tmp/shot.jpg'));
        when(() => repository.scanReceipt(any())).thenAnswer((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return Ok(_scanned);
        });
      },
      build: build,
      act: (cubit) async {
        final first = cubit.scan();
        // Mid-upload, the way an impatient second tap lands.
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await cubit.scan();
        await first;
      },
      verify: (_) {
        // One camera, one upload. The screen used to allow both twice.
        verify(() => repository.pickReceiptImage()).called(1);
        verify(() => repository.scanReceipt(any())).called(1);
      },
    );

    blocTest<ScanReceiptCubit, ScanReceiptState>(
      'is allowed again once the scan has landed',
      setUp: () {
        when(
          () => repository.pickReceiptImage(),
        ).thenAnswer((_) async => const Ok('/tmp/shot.jpg'));
        when(
          () => repository.scanReceipt(any()),
        ).thenAnswer((_) async => Ok(_scanned));
      },
      build: build,
      act: (cubit) async {
        await cubit.scan();
        await cubit.scan();
      },
      verify: (_) => verify(() => repository.pickReceiptImage()).called(2),
    );
  });
}
