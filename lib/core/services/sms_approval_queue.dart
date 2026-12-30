import 'package:hive_flutter/hive_flutter.dart';

import '../utils/app_logger.dart';

/// What the person tapped on a capture notification.
enum SmsApprovalAction { approve, delete }

/// One answer, with everything needed to carry it out.
class SmsApprovalAnswer {
  const SmsApprovalAnswer({
    required this.recordId,
    required this.action,
    required this.rawText,
    required this.merchant,
    required this.category,
    required this.amountMinor,
    required this.dateTime,
    required this.isIncome,
  });

  final String recordId;
  final SmsApprovalAction action;

  /// The message itself, kept so the record can be written again with its new
  /// status rather than fetched back.
  final String rawText;

  final String merchant;
  final String category;
  final int amountMinor;
  final DateTime dateTime;
  final bool isIncome;

  Map<String, Object?> toEntry() => {
    'action': action.name,
    'rawText': rawText,
    'merchant': merchant,
    'category': category,
    'amountMinor': amountMinor,
    'dateTime': dateTime.toUtc().toIso8601String(),
    'isIncome': isIncome,
  };

  /// Null when the entry is from an older build, or damaged. A half-read
  /// answer must not become a transaction with a missing amount.
  static SmsApprovalAnswer? fromEntry(String recordId, Object? raw) {
    if (raw is! Map) return null;

    final action = SmsApprovalAction.values
        .where((value) => value.name == raw['action'])
        .firstOrNull;
    final amountMinor = raw['amountMinor'];
    final dateTime = DateTime.tryParse('${raw['dateTime']}');

    if (action == null || amountMinor is! int || dateTime == null) return null;

    return SmsApprovalAnswer(
      recordId: recordId,
      action: action,
      rawText: '${raw['rawText'] ?? ''}',
      merchant: '${raw['merchant'] ?? ''}',
      category: '${raw['category'] ?? ''}',
      amountMinor: amountMinor,
      dateTime: dateTime,
      isIncome: raw['isIncome'] == true,
    );
  }
}

/// Answers tapped on a notification, waiting to be carried out.
///
/// A notification action can be tapped while Fynx is not running. Android
/// hands that to a fresh Dart isolate with no service locator, no HTTP client
/// and no signed-in session, so the work itself cannot happen there. What can
/// happen there is writing one line to Hive, which is what this is.
///
/// The queue is drained in the app's own isolate — on the next launch, or
/// straight away if the app was already open — where the repositories exist.
/// So a tap is never lost and never half-applied: either the answer is still
/// in the queue, or it has been carried out in full.
class SmsApprovalQueue {
  const SmsApprovalQueue._();

  static const String boxName = 'sms_approval_answers';

  /// Records an answer. Safe to call from a background isolate.
  static Future<void> add(SmsApprovalAnswer answer) async {
    try {
      final box = await Hive.openBox(boxName);
      // Keyed by the record, so tapping Approve and then Delete on the same
      // notification leaves the later answer rather than both.
      await box.put(answer.recordId, answer.toEntry());
    } catch (error) {
      AppLogger.error('sms_capture', 'could not queue the answer', error);
    }
  }

  /// Every answer waiting.
  static Future<List<SmsApprovalAnswer>> pending() async {
    try {
      final box = await Hive.openBox(boxName);
      final answers = <SmsApprovalAnswer>[];
      for (final key in box.keys.toList()) {
        if (key is! String) {
          await box.delete(key);
          continue;
        }
        final answer = SmsApprovalAnswer.fromEntry(key, box.get(key));
        if (answer == null) {
          await box.delete(key);
          continue;
        }
        answers.add(answer);
      }
      return answers;
    } catch (error) {
      AppLogger.error('sms_capture', 'could not read the answers', error);
      return const [];
    }
  }

  /// Forgets one answer, once it has been carried out in full.
  static Future<void> clear(String recordId) async {
    try {
      final box = await Hive.openBox(boxName);
      await box.delete(recordId);
    } catch (error) {
      AppLogger.error('sms_capture', 'could not clear the answer', error);
    }
  }
}
