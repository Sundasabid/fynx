import 'dart:async';

import 'package:another_telephony/telephony.dart';
import 'package:flutter/widgets.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/money/money.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/token_store.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/settings_service.dart';
import '../../core/utils/app_logger.dart';
import '../../domain/entities/forwarded_sms.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repositories/category_repository.dart';
import '../../domain/repositories/forwarded_sms_repository.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../datasources/category_remote_data_source.dart';
import '../datasources/forwarded_sms_remote_data_source.dart';
import '../datasources/transaction_remote_data_source.dart';
import '../repositories/api_category_repository.dart';
import '../repositories/api_forwarded_sms_repository.dart';
import '../repositories/api_transaction_repository.dart';

/// Automatic SMS-based transaction capture (Settings toggle, off by
/// default). Reuses the exact same AI parser and validation the manual
/// "forward one SMS" feature already uses — the only new work here is the
/// automatic trigger (background SMS listener) and headless save path.
///
/// What happens once the parser answers is the person's choice, kept in
/// Settings as [SmsCaptureMode] (audit M14):
///
/// * [SmsCaptureMode.askFirst], the default — the record is saved as
///   `pendingApproval` and a notification offers Approve or Delete. Nothing
///   reaches the ledger or the balance until they say so, because the AI's
///   reading of somebody's own money should not change their balance before
///   they have seen it.
/// * [SmsCaptureMode.autoAdd] — logged straight away, with a notice saying
///   so, and deletable afterwards like any other transaction.
/// The repositories one capture needs.
typedef _CaptureStack = ({
  CategoryRepository categories,
  ForwardedSmsRepository sms,
  TransactionRepository transactions,
});

class SmsAutoCaptureService {
  SmsAutoCaptureService._();

  /// Built once per isolate, and deliberately not taken from `di`.
  ///
  /// An SMS arriving while the app is closed runs
  /// [smsBackgroundMessageHandler] in a fresh headless Dart isolate, where
  /// the service locator `main` filled in does not exist — every isolate has
  /// its own memory. Rather than register the whole app in a background
  /// isolate to save one transaction, this builds the three repositories it
  /// actually uses. In the foreground isolate it is the same code and one
  /// extra client, which is the price of the path working at all when the
  /// app is not running.
  static _CaptureStack? _stack;

  /// The stack, or null when nobody is signed in.
  ///
  /// A signed-out phone has nothing to attach a transaction to, so the
  /// message stays queued rather than being thrown away: somebody who
  /// signs in later still gets the messages that arrived meanwhile.
  static Future<_CaptureStack?> _backend() async {
    final tokens = TokenStore();
    await tokens.load();
    if (!tokens.hasSession) return null;

    final existing = _stack;
    if (existing != null) return existing;

    final client = ApiClient.create(
      tokens: tokens,
      // Nothing to navigate to from a background isolate. The interceptor
      // has already cleared the tokens, which is what matters: the next
      // message sees no session and stays queued.
      onSessionExpired: () async {},
    );

    return _stack = (
      categories: ApiCategoryRepository(CategoryRemoteDataSource(client)),
      sms: ApiForwardedSmsRepository(ForwardedSmsRemoteDataSource(client)),
      transactions: ApiTransactionRepository(
        TransactionRemoteDataSource(client),
      ),
    );
  }

  /// Case-insensitive substring match against the SMS sender id — carriers
  /// often prefix/suffix the short code (e.g. "JazzCash", "JAZZCASH-BNK"),
  /// so this intentionally isn't an exact-match allow-list.
  static const List<String> knownFinancialSenders = [
    'HBL',
    'MEEZAN',
    'JAZZCASH',
    'EASYPAISA',
    'UBL',
    'ALLIED',
    'ABL',
    'MCB',
    'BANKALFALAH',
    'ALFALAH',
    'STANDARDCHARTERED',
    'SCBPK',
    'NAYAPAY',
  ];

  /// Strong, bank-statement-specific verbs. Deliberately excludes generic
  /// words like "balance" or "paid" that also show up in promotional SMS
  /// (e.g. "Rs.608 balance" in a data-bundle offer), since those would
  /// otherwise false-positive past this filter.
  static final RegExp _transactionVerbPattern = RegExp(
    r'\b(RECEIVED|DEBITED|CREDITED|WITHDRAWN|TRANSFERRED|DEDUCTED|SPENT)\b',
  );

  /// Matches amounts like "PKR 7,000.00" or "Rs.1020" / "Rs 1,020".
  static final RegExp _amountPattern = RegExp(
    r'(PKR|RS\.?)\s*[\d,]+(\.\d{1,2})?',
  );

  /// True if the message body itself reads like a real account transaction
  /// notification, independent of who the sender claims to be.
  static bool _looksLikeTransaction(String body) {
    final normalized = body.toUpperCase();
    return _amountPattern.hasMatch(normalized) &&
        _transactionVerbPattern.hasMatch(normalized);
  }

  /// Many Pakistani banks/wallets send alerts from short numeric codes
  /// (e.g. "8079", "8558") rather than a readable name like "HBL" — those
  /// never match [knownFinancialSenders], so this also falls back to a
  /// content heuristic on the message body itself. A false positive here
  /// only costs one extra AI-parse call (which itself discards non-financial
  /// messages) — never a wrongly-saved transaction — so this is deliberately
  /// permissive in favor of not silently dropping real alerts.
  static bool isFinancialSender(String? sender, String? body) {
    if (sender == null || sender.isEmpty) return false;
    final normalized = sender.toUpperCase();
    if (knownFinancialSenders.any(normalized.contains)) return true;
    return body != null && _looksLikeTransaction(body);
  }

  static const _pendingBoxName = 'sms_pending_capture_queue';

  static Future<Box> _openPendingBox() => Hive.openBox(_pendingBoxName);

  /// What the person chose in Settings.
  ///
  /// Read straight from the Hive box rather than through [SettingsService],
  /// for the same reason the repositories here are not taken from `di`: a
  /// message arriving while the app is closed runs in a fresh isolate where
  /// neither exists. Hive itself is safe to open again there.
  ///
  /// Anything unreadable means [SmsCaptureMode.askFirst]: the safe answer is
  /// the one that does not change a balance.
  static Future<SmsCaptureMode> _captureMode() async {
    try {
      final box = await Hive.openBox(SettingsService.settingsBoxName);
      final stored = box.get(SettingsService.smsCaptureModeKey) as String?;
      return SmsCaptureMode.values.firstWhere(
        (mode) => mode.name == stored,
        orElse: () => SmsCaptureMode.askFirst,
      );
    } catch (error) {
      AppLogger.error('sms_capture', 'could not read the capture mode', error);
      return SmsCaptureMode.askFirst;
    }
  }

  /// Queues a financial-sender SMS that failed to parse for a reason that
  /// might resolve itself (no network, timeout) rather than discarding it —
  /// drained again via [drainPendingQueue] on the next opportunity.
  static Future<void> _queueForRetry(
    String sender,
    String body,
    DateTime receivedAt,
  ) async {
    final box = await _openPendingBox();
    await box.put(const Uuid().v4(), {
      'sender': sender,
      'body': body,
      'receivedAt': receivedAt.toIso8601String(),
    });
  }

  /// Retries every queued SMS — called on app cold start and opportunistically
  /// whenever a new SMS triggers the listener (connectivity is most likely
  /// present right then too). Entries that still fail stay queued.
  static Future<void> drainPendingQueue() async {
    final box = await _openPendingBox();
    for (final key in box.keys.toList()) {
      final entry = box.get(key);
      if (entry is! Map) continue;
      final sender = entry['sender'] as String?;
      final body = entry['body'] as String?;
      final receivedAtRaw = entry['receivedAt'] as String?;
      if (sender == null || body == null) {
        await box.delete(key);
        continue;
      }
      final receivedAt = receivedAtRaw != null
          ? DateTime.tryParse(receivedAtRaw)
          : null;
      final succeeded = await _captureOne(
        sender,
        body,
        receivedAt ?? DateTime.now(),
      );
      if (succeeded) await box.delete(key);
    }
  }

  /// Core capture pipeline for one SMS already confirmed to be from a known
  /// financial sender. Returns true on a definitive outcome (saved, or
  /// genuinely not a transaction) and false only on a retryable failure.
  static Future<bool> _captureOne(
    String sender,
    String body,
    DateTime receivedAt,
  ) async {
    try {
      final backend = await _backend();
      if (backend == null) {
        AppLogger.debug('sms_capture', 'signed out; message stays queued');
        return false;
      }

      final result = await backend.sms.parseWithAI(body);

      if (result case Err(:final failure)) {
        // A retryable failure (offline, timeout, provider busy, signed out)
        // stays queued; an implausible amount or a message the parser
        // rejected outright is as handled as it will ever be.
        AppLogger.error('sms_capture', 'parse failed', failure);
        return !_isRetryable(failure);
      }

      final parsed = result.valueOrNull;
      if (parsed == null) {
        // The model looked at it and decided this isn't a transaction
        // (OTP-like wording from a bank sender, a balance-check reply,
        // etc.) — a real decision, not a failure, so never retried.
        return true;
      }

      final recordId = const Uuid().v4();
      final transactionId = 'tx_$recordId';
      // Typed, and in minor units, straight from the repository. This used to
      // read `parsed['amount'] as num` out of a raw map -- a key the API does
      // not send, so every message threw a TypeError here, was logged as
      // "capture failed, will retry later", and was retried forever. SMS
      // capture never once worked (CLAUDE.md §5, never-ignore rule 10).
      final amountMinor = parsed.amountMinor;
      final merchantName = parsed.merchant;
      final category = parsed.category;
      final isIncome = parsed.isIncome;

      final mode = await _captureMode();
      final holdForApproval = mode == SmsCaptureMode.askFirst;

      final saved = await backend.sms.saveForwardedSms(
        ForwardedSmsEntity(
          id: recordId,
          rawText: body,
          status: holdForApproval
              ? ForwardedSmsStatus.pendingApproval
              : ForwardedSmsStatus.parsed,
          merchantName: merchantName,
          amountMinor: amountMinor,
          category: category,
          isIncome: isIncome,
          dateTime: receivedAt,
          // Nothing to point at yet when it is held: the transaction is
          // written on approval, not now.
          transactionId: holdForApproval ? null : transactionId,
        ),
      );
      if (saved case Err(:final failure)) {
        AppLogger.error('sms_capture', 'history record not saved', failure);
        return !_isRetryable(failure);
      }

      if (holdForApproval) {
        // The balance is untouched. The notification carries the two answers,
        // and the Messages screen holds the same pair for anyone who dismissed
        // it (audit M14).
        await NotificationService().showCaptureForApproval(
          recordId: recordId,
          rawText: body,
          merchant: merchantName,
          category: category,
          amountMinor: amountMinor,
          dateTime: receivedAt,
          isIncome: isIncome,
          sender: sender,
        );
        return true;
      }

      final logged = await backend.transactions.addTransaction(
        TransactionEntity(
          id: transactionId,
          merchant: merchantName,
          category: category,
          amountMinor: amountMinor,
          dateTime: receivedAt,
          paymentMethod: 'Bank/SMS',
          isIncome: isIncome,
          source: TransactionSource.sms,
          smsRecordId: recordId,
        ),
      );
      if (logged case Err(:final failure)) {
        AppLogger.error('sms_capture', 'transaction not logged', failure);
        return !_isRetryable(failure);
      }

      await NotificationService().showInstant(
        id: transactionId.hashCode,
        title: isIncome ? 'Income logged' : 'Expense logged',
        body: '$merchantName — ${Money.format(amountMinor)} (from $sender)',
      );

      return true;
    } catch (e) {
      // Nothing here reaches the user, so this is a log, not a message.
      AppLogger.error('sms_capture', 'capture failed, will retry later', e);
      return false;
    }
  }

  /// Whether leaving this SMS in the retry queue could still help.
  ///
  /// Bad input will fail the same way forever, and so will a duplicate id;
  /// a connectivity, server or signed-out failure will not.
  static bool _isRetryable(Failure failure) => switch (failure) {
    ValidationFailure() || NotFoundFailure() || ConflictFailure() => false,
    _ => true,
  };

  /// Whether the person still has automatic capture switched on.
  ///
  /// Read from Hive rather than from [SettingsService], for the same reason
  /// as [_captureMode]: the background isolate has neither DI nor an
  /// initialised service. Anything unreadable counts as off — the safe
  /// answer is the one that does not read somebody's bank messages.
  static Future<bool> _captureEnabled() async {
    try {
      final box = await Hive.openBox(SettingsService.settingsBoxName);
      return box.get(
            SettingsService.smsAutoCaptureEnabledKey,
            defaultValue: false,
          )
          as bool;
    } catch (error) {
      AppLogger.error(
        'sms_capture',
        'could not read the capture switch',
        error,
      );
      return false;
    }
  }

  /// Entry point shared by the foreground and background handlers.
  static Future<void> handleIncomingSms(String? sender, String? body) async {
    // The switch is checked here, at the one door both handlers come
    // through, and not only where the listener is registered. The platform
    // receiver outlives the toggle: turning capture off left the telephony
    // listener live for the rest of the process, and the OS keeps the
    // background receiver registered across launches, so messages went on
    // being read and written as transactions after the person had switched
    // the feature off.
    if (!await _captureEnabled()) return;

    if (!isFinancialSender(sender, body) || body == null || body.isEmpty) {
      return;
    }

    // A build with no server address cannot save anything, and queueing
    // would only grow a list nothing will ever drain.
    if (!ApiConfig.isConfigured) return;

    final succeeded = await _captureOne(sender!, body, DateTime.now());
    if (!succeeded) {
      await _queueForRetry(sender, body, DateTime.now());
    }
    // Whatever else might be pending from an earlier offline moment, this
    // is as good a connectivity opportunity as any to retry it too.
    await drainPendingQueue();
  }
}

/// Must be a top-level function (not a class method) — this is what
/// `another_telephony` invokes in a fresh headless Dart isolate when an SMS
/// arrives while the app isn't in the foreground.
@pragma('vm:entry-point')
void smsBackgroundMessageHandler(SmsMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await SmsAutoCaptureService.handleIncomingSms(message.address, message.body);
}
