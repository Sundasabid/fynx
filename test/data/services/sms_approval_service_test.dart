// Audit reference: AUDIT_REPORT.md — M14 (automatic SMS capture had no review
// step).
//
// Automatic capture used to write the transaction the moment the parser
// answered, so a misread amount changed somebody's balance before they had
// seen it. Under SmsCaptureMode.askFirst the record is held and a notification
// offers Approve or Delete; this is the half that carries the answer out.
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/services/sms_approval_queue.dart';
import 'package:penny/data/services/sms_approval_service.dart';
import 'package:penny/domain/entities/forwarded_sms.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/forwarded_sms_repository.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';

class _Sms extends Mock implements ForwardedSmsRepository {}

class _Transactions extends Mock implements TransactionRepository {}

const _recordId = '550e8400-e29b-41d4-a716-446655440000';

SmsApprovalAnswer _answer(SmsApprovalAction action) => SmsApprovalAnswer(
  recordId: _recordId,
  action: action,
  rawText: 'HBL: Rs. 1,250.50 debited',
  merchant: 'Imtiaz',
  category: 'Groceries',
  amountMinor: 125050,
  dateTime: DateTime.utc(2026, 12, 24),
  isIncome: false,
);

void main() {
  late _Sms sms;
  late _Transactions transactions;

  setUpAll(() {
    registerFallbackValue(
      ForwardedSmsEntity(
        id: _recordId,
        rawText: 'x',
        status: ForwardedSmsStatus.pendingApproval,
        dateTime: DateTime.utc(2026),
      ),
    );
    registerFallbackValue(
      TransactionEntity(
        id: 'tx',
        merchant: 'm',
        category: 'c',
        amountMinor: 1,
        dateTime: DateTime.utc(2026),
        paymentMethod: 'Bank/SMS',
        isIncome: false,
        source: TransactionSource.sms,
      ),
    );
  });

  setUp(() {
    sms = _Sms();
    transactions = _Transactions();
  });

  SmsApprovalService build() => SmsApprovalService(
    smsRepository: sms,
    transactionRepository: transactions,
  );

  group('reading an answer back', () {
    test('a complete entry comes back whole', () {
      final answer = SmsApprovalAnswer.fromEntry(
        _recordId,
        _answer(SmsApprovalAction.approve).toEntry(),
      );

      expect(answer, isNotNull);
      expect(answer!.action, SmsApprovalAction.approve);
      expect(answer.merchant, 'Imtiaz');
      expect(answer.amountMinor, 125050);
      expect(answer.dateTime, DateTime.utc(2026, 12, 24));
      expect(answer.isIncome, isFalse);
    });

    test('an entry with no amount is refused, not defaulted to zero', () {
      final entry = _answer(SmsApprovalAction.approve).toEntry()
        ..remove('amountMinor');

      // A half-read answer must not become a transaction of nothing.
      expect(SmsApprovalAnswer.fromEntry(_recordId, entry), isNull);
    });

    test('an entry with an unknown action is refused', () {
      final entry = _answer(SmsApprovalAction.approve).toEntry()
        ..['action'] = 'maybe';

      expect(SmsApprovalAnswer.fromEntry(_recordId, entry), isNull);
    });

    test('something that is not a map at all is refused', () {
      expect(SmsApprovalAnswer.fromEntry(_recordId, 'approve'), isNull);
    });
  });

  group('approving', () {
    test('writes the transaction, then marks the record logged', () async {
      when(
        () => transactions.addTransaction(any()),
      ).thenAnswer((_) async => const Ok(null));
      when(
        () => sms.saveForwardedSms(any()),
      ).thenAnswer((_) async => const Ok(null));

      await build().apply(_answer(SmsApprovalAction.approve));

      final logged =
          verify(
                () => transactions.addTransaction(captureAny()),
              ).captured.single
              as TransactionEntity;
      expect(logged.amountMinor, 125050);
      expect(logged.merchant, 'Imtiaz');
      expect(logged.source, TransactionSource.sms);
      expect(logged.smsRecordId, _recordId);

      final saved =
          verify(() => sms.saveForwardedSms(captureAny())).captured.single
              as ForwardedSmsEntity;
      expect(saved.status, ForwardedSmsStatus.parsed);
      expect(saved.transactionId, 'tx_$_recordId');
    });

    test('a transaction that will not save leaves the answer queued', () async {
      when(
        () => transactions.addTransaction(any()),
      ).thenAnswer((_) async => const Err(NetworkFailure()));

      final done = await build().apply(_answer(SmsApprovalAction.approve));

      // Not carried out, so the next drain tries again rather than losing it.
      expect(done, isFalse);
      verifyNever(() => sms.saveForwardedSms(any()));
    });

    test('a transaction already in the ledger is not added twice', () async {
      when(() => transactions.addTransaction(any())).thenAnswer(
        (_) async => const Err(ConflictFailure(message: 'Already logged.')),
      );
      when(
        () => sms.saveForwardedSms(any()),
      ).thenAnswer((_) async => const Ok(null));

      // A drain that wrote the transaction and then failed on the record runs
      // again; approving twice must not leave two copies.
      final done = await build().apply(_answer(SmsApprovalAction.approve));

      expect(done, isTrue);
      verify(() => sms.saveForwardedSms(any())).called(1);
    });

    test('a record that will not update leaves the answer queued', () async {
      when(
        () => transactions.addTransaction(any()),
      ).thenAnswer((_) async => const Ok(null));
      when(
        () => sms.saveForwardedSms(any()),
      ).thenAnswer((_) async => const Err(NetworkFailure()));

      expect(await build().apply(_answer(SmsApprovalAction.approve)), isFalse);
    });
  });

  group('deleting', () {
    test('drops the record and writes no transaction', () async {
      when(
        () => sms.deleteForwardedSms(any()),
      ).thenAnswer((_) async => const Ok(null));

      final done = await build().apply(_answer(SmsApprovalAction.delete));

      expect(done, isTrue);
      verify(() => sms.deleteForwardedSms(_recordId)).called(1);
      verifyNever(() => transactions.addTransaction(any()));
    });

    test('a record already gone is the outcome that was asked for', () async {
      when(() => sms.deleteForwardedSms(any())).thenAnswer(
        (_) async => const Err(NotFoundFailure(message: 'Record not found')),
      );

      expect(await build().apply(_answer(SmsApprovalAction.delete)), isTrue);
    });

    test('a delete that could not reach the server stays queued', () async {
      when(
        () => sms.deleteForwardedSms(any()),
      ).thenAnswer((_) async => const Err(NetworkFailure()));

      expect(await build().apply(_answer(SmsApprovalAction.delete)), isFalse);
    });
  });
}
