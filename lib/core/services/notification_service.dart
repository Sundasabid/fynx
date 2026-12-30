import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../money/money.dart';
import 'sms_approval_queue.dart';

/// The notification an automatically captured message raises when it is
/// waiting to be approved (audit M14).
const String smsApprovalCategory = 'sms_capture_approval';
const String _approveActionId = 'sms_capture_approve';
const String _deleteActionId = 'sms_capture_delete';

/// Records a tapped answer, from whichever isolate the tap arrives in.
///
/// Top-level and marked as an entry point because Android runs this in a
/// fresh isolate when the app is not in memory: the tear-off has to survive
/// tree-shaking and be addressable from native code.
@pragma('vm:entry-point')
void handleSmsApprovalResponse(NotificationResponse response) {
  final action = switch (response.actionId) {
    _approveActionId => SmsApprovalAction.approve,
    _deleteActionId => SmsApprovalAction.delete,
    // The body was tapped rather than a button: that opens the app at the
    // Messages screen, where the same pair of answers is offered. Nothing to
    // record.
    _ => null,
  };
  if (action == null) return;

  final answer = _answerFrom(response.payload, action);
  if (answer == null) return;

  // Only a line in Hive. The work itself needs a signed-in session and an
  // HTTP client, neither of which exists in a background isolate, so the
  // app's own isolate drains this queue.
  unawaited(SmsApprovalQueue.add(answer));
}

/// The notification's payload, read back.
///
/// The record travels in the payload rather than being fetched by id,
/// because this runs where there is no session to fetch it with.
SmsApprovalAnswer? _answerFrom(String? payload, SmsApprovalAction action) {
  if (payload == null || payload.isEmpty) return null;

  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map) return null;
    final recordId = decoded['id'];
    if (recordId is! String || recordId.isEmpty) return null;

    return SmsApprovalAnswer.fromEntry(recordId, {
      ...decoded,
      'action': action.name,
    });
  } on FormatException {
    // Nothing is logged: the payload restates somebody's bank message.
    return null;
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  NotificationService._internal();

  Future<void> init() async {
    tz.initializeTimeZones();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // Not const: DarwinNotificationAction.plain is a factory, so the category
    // list below cannot be a constant.
    final initializationSettingsIOS = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      // iOS wants its actions declared up front, as a category; Android
      // carries them on the notification itself.
      notificationCategories: [
        DarwinNotificationCategory(
          smsApprovalCategory,
          actions: [
            DarwinNotificationAction.plain(_approveActionId, 'Approve'),
            DarwinNotificationAction.plain(
              _deleteActionId,
              'Delete',
              options: {DarwinNotificationActionOption.destructive},
            ),
          ],
        ),
      ],
    );

    final initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      // Both halves, because an answer is as likely to be tapped while Fynx is
      // closed as while it is open. Without these the buttons did nothing at
      // all.
      onDidReceiveNotificationResponse: handleSmsApprovalResponse,
      onDidReceiveBackgroundNotificationResponse: handleSmsApprovalResponse,
    );
  }

  Future<void> requestPermissions() async {
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestExactAlarmsPermission();
  }

  Future<void> scheduleBillReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
  }) async {
    final notificationDate = scheduledDate.subtract(const Duration(days: 2));

    if (notificationDate.isBefore(DateTime.now())) {
      return;
    }

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(notificationDate, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'subscription_channel',
          'Subscription Reminders',
          channelDescription: 'Reminders for upcoming bills and subscriptions',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  Future<void> cancelReminder(int id) async {
    await flutterLocalNotificationsPlugin.cancel(id: id);
  }

  /// Fires immediately — used for "FYI, this just happened" notices (e.g.
  /// an auto-captured SMS transaction) rather than a scheduled reminder.
  Future<void> showInstant({
    required int id,
    required String title,
    required String body,
  }) async {
    await flutterLocalNotificationsPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'sms_capture_channel',
          'Automatic Transaction Capture',
          channelDescription:
              'Notices when a transaction is auto-captured from an SMS',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
    );
  }

  /// Asks about a captured message before it reaches the ledger.
  ///
  /// Under `SmsCaptureMode.askFirst` nothing has been written yet: the record
  /// is held and these two buttons are the answer. The amount is in the body
  /// on purpose -- the whole point is that the person can check the figure
  /// without opening the app.
  Future<void> showCaptureForApproval({
    required String recordId,
    required String rawText,
    required String merchant,
    required String category,
    required int amountMinor,
    required DateTime dateTime,
    required bool isIncome,
    required String sender,
  }) async {
    await flutterLocalNotificationsPlugin.show(
      // Stable per record, so a second notification for the same message
      // replaces the first rather than stacking.
      id: recordId.hashCode,
      title: isIncome ? 'Income found in an SMS' : 'Expense found in an SMS',
      body: '$merchant — ${Money.format(amountMinor)} (from $sender)',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'sms_capture_approval_channel',
          'Transactions awaiting approval',
          channelDescription:
              'Asks before a transaction read from an SMS is logged',
          importance: Importance.high,
          priority: Priority.high,
          actions: [
            AndroidNotificationAction(
              _approveActionId,
              'Approve',
              // Handled in the background: tapping it must not have to open
              // the app, which is the difference the person asked for.
              showsUserInterface: false,
              cancelNotification: true,
            ),
            AndroidNotificationAction(
              _deleteActionId,
              'Delete',
              showsUserInterface: false,
              cancelNotification: true,
            ),
          ],
        ),
        iOS: DarwinNotificationDetails(categoryIdentifier: smsApprovalCategory),
      ),
      // Everything the answer needs, because the isolate that reads it has no
      // session to fetch the record with.
      payload: jsonEncode({
        'id': recordId,
        'rawText': rawText,
        'merchant': merchant,
        'category': category,
        'amountMinor': amountMinor,
        'dateTime': dateTime.toUtc().toIso8601String(),
        'isIncome': isIncome,
      }),
    );
  }

  /// Takes down the question once it has been answered inside the app.
  Future<void> cancelApprovalPrompt(String recordId) =>
      flutterLocalNotificationsPlugin.cancel(id: recordId.hashCode);
}
