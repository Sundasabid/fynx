import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/sms_approval_queue.dart';
import '../../core/utils/app_logger.dart';
import '../../domain/entities/forwarded_sms.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repositories/forwarded_sms_repository.dart';
import '../../domain/repositories/transaction_repository.dart';

/// Carries out the answers tapped on capture notifications.
///
/// The tap itself lands in whatever isolate Android chooses, often with Fynx
/// not running at all, so it only writes the answer to
/// [SmsApprovalQueue]. This is the other half: it runs in the app's own
/// isolate, where there is a signed-in session and an HTTP client, and turns
/// each answer into the write it stands for.
///
/// An answer stays in the queue until it has been carried out in full, so a
/// failure here is not a lost tap — the next drain tries again. Approving
/// twice is safe: the record is saved by id, and the transaction carries the
/// same derived id both times.
class SmsApprovalService {
  const SmsApprovalService({
    required ForwardedSmsRepository smsRepository,
    required TransactionRepository transactionRepository,
    this.notifications,
  }) : _sms = smsRepository,
       _transactions = transactionRepository;

  final ForwardedSmsRepository _sms;
  final TransactionRepository _transactions;

  /// Left out in tests, where there is no plugin to take a notification down.
  final NotificationService? notifications;

  /// Works through every waiting answer.
  ///
  /// Called on app start and when the app comes back to the foreground, which
  /// is when a tap from a notification is most likely to have just happened.
  Future<void> drain() async {
    for (final answer in await SmsApprovalQueue.pending()) {
      if (await apply(answer)) {
        await SmsApprovalQueue.clear(answer.recordId);
        await notifications?.cancelApprovalPrompt(answer.recordId);
      }
    }
  }

  /// Carries out one answer. True once it is done in full; false leaves it in
  /// the queue for the next drain.
  Future<bool> apply(SmsApprovalAnswer answer) async => switch (answer.action) {
    SmsApprovalAction.approve => await _approve(answer),
    SmsApprovalAction.delete => await _delete(answer),
  };

  /// Writes the transaction, then marks the record as logged.
  ///
  /// In that order on purpose: if the second write fails, the answer stays
  /// queued and the next drain repeats both. The other order could leave a
  /// record claiming a transaction that was never written.
  Future<bool> _approve(SmsApprovalAnswer answer) async {
    final transactionId = 'tx_${answer.recordId}';

    final logged = await _transactions.addTransaction(
      TransactionEntity(
        id: transactionId,
        merchant: answer.merchant,
        category: answer.category,
        amountMinor: answer.amountMinor,
        dateTime: answer.dateTime,
        paymentMethod: 'Bank/SMS',
        isIncome: answer.isIncome,
        source: TransactionSource.sms,
        smsRecordId: answer.recordId,
      ),
    );
    // A conflict means this transaction is already in the ledger, from a
    // drain that got this far and then failed on the record below. Approving
    // it again must not add a second copy, so that counts as done.
    if (logged case Err(:final failure) when !_isAlreadyDone(failure)) {
      AppLogger.error(
        'sms_capture',
        'approved transaction not logged',
        failure,
      );
      return false;
    }

    final saved = await _sms.saveForwardedSms(
      ForwardedSmsEntity(
        id: answer.recordId,
        rawText: answer.rawText,
        status: ForwardedSmsStatus.parsed,
        merchantName: answer.merchant,
        amountMinor: answer.amountMinor,
        category: answer.category,
        isIncome: answer.isIncome,
        dateTime: answer.dateTime,
        transactionId: transactionId,
      ),
    );
    if (saved case Err(:final failure)) {
      AppLogger.error('sms_capture', 'approved record not updated', failure);
      return false;
    }

    return true;
  }

  /// Drops the record. No transaction was ever written, so there is nothing
  /// else to undo.
  Future<bool> _delete(SmsApprovalAnswer answer) async {
    final removed = await _sms.deleteForwardedSms(answer.recordId);
    // Already gone is the outcome that was asked for.
    if (removed case Err(:final failure) when !_isAlreadyDone(failure)) {
      AppLogger.error('sms_capture', 'rejected record not deleted', failure);
      return false;
    }
    return true;
  }

  /// Whether the server is telling us the work is already done.
  static bool _isAlreadyDone(Object failure) =>
      failure is ConflictFailure || failure is NotFoundFailure;
}
