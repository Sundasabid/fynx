// Audit reference: AUDIT_REPORT.md — H11 (ReceiptDetailPage called the
// repository from its own initState) and CLAUDE.md never-ignore rules 3
// and 4.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/domain/entities/receipt.dart';
import 'package:penny/domain/repositories/receipt_repository.dart';
import 'package:penny/presentation/bloc/receipt/receipt_detail_cubit.dart';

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
  late _Receipts repository;

  setUp(() => repository = _Receipts());

  ReceiptDetailCubit build() =>
      ReceiptDetailCubit(receiptRepository: repository, receiptId: 'r1');

  blocTest<ReceiptDetailCubit, ReceiptDetailState>(
    'the receipt arrives',
    setUp: () => when(
      () => repository.getReceiptById('r1'),
    ).thenAnswer((_) async => Ok(_receipt)),
    build: build,
    act: (cubit) => cubit.load(),
    verify: (_) => verify(() => repository.getReceiptById('r1')).called(1),
    expect: () => [
      isA<ReceiptDetailState>()
          .having((s) => s.isLoading, 'isLoading', false)
          .having((s) => s.receipt, 'receipt', _receipt)
          .having((s) => s.errorMessage, 'errorMessage', isNull),
    ],
  );

  blocTest<ReceiptDetailCubit, ReceiptDetailState>(
    'a receipt that is not there is not an error to retry',
    setUp: () => when(
      () => repository.getReceiptById('r1'),
    ).thenAnswer((_) async => const Ok(null)),
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [
      isA<ReceiptDetailState>()
          .having((s) => s.isMissing, 'isMissing', true)
          .having((s) => s.failure, 'failure', isNull)
          .having(
            (s) => s.errorMessage,
            'errorMessage',
            'That receipt is no longer here.',
          ),
    ],
  );

  blocTest<ReceiptDetailCubit, ReceiptDetailState>(
    'a failed read keeps the failure, so the screen can offer Retry',
    setUp: () => when(
      () => repository.getReceiptById('r1'),
    ).thenAnswer((_) async => const Err(NetworkFailure())),
    build: build,
    act: (cubit) => cubit.load(),
    expect: () => [
      isA<ReceiptDetailState>()
          .having((s) => s.isMissing, 'isMissing', false)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>())
          .having((s) => s.errorMessage, 'errorMessage', isNotNull),
    ],
  );

  blocTest<ReceiptDetailCubit, ReceiptDetailState>(
    'Retry goes back to loading before it asks again',
    setUp: () {
      var call = 0;
      when(() => repository.getReceiptById('r1')).thenAnswer((_) async {
        call += 1;
        return call == 1 ? const Err(NetworkFailure()) : Ok(_receipt);
      });
    },
    build: build,
    act: (cubit) async {
      await cubit.load();
      await cubit.load();
    },
    expect: () => [
      isA<ReceiptDetailState>().having(
        (s) => s.failure,
        'failure',
        isA<NetworkFailure>(),
      ),
      // The spinner comes back, so a slow retry does not leave the old error
      // on screen looking like the answer to the second tap.
      isA<ReceiptDetailState>()
          .having((s) => s.isLoading, 'isLoading', true)
          .having((s) => s.failure, 'failure', isNull),
      isA<ReceiptDetailState>().having((s) => s.receipt, 'receipt', _receipt),
    ],
  );

  test('an answer that lands after the screen is gone is dropped', () async {
    when(() => repository.getReceiptById('r1')).thenAnswer(
      (_) =>
          Future.delayed(const Duration(milliseconds: 20), () => Ok(_receipt)),
    );

    final cubit = build();
    final pending = cubit.load();
    await cubit.close();

    // No "emit after close" throw: the screen was popped while the read was
    // in flight (CLAUDE.md never-ignore rule 12).
    await expectLater(pending, completes);
  });
}
