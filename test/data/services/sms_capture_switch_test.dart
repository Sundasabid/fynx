// Audit reference: AUDIT_REPORT.md — M9 and CLAUDE.md never-ignore rule 3.
// This was fifty lines inside the Settings screen's State: two runtime
// permission requests, a platform listener registration and two writes to
// SettingsService, none of it testable.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/data/services/sms_capture_switch.dart';

/// Only the two methods the switch touches; everything else would be a
/// mistake for it to call.
class _Settings implements SettingsService {
  bool enabled = false;
  int writes = 0;

  @override
  bool isSmsAutoCaptureEnabled() => enabled;

  @override
  Future<void> setSmsAutoCaptureEnabled(bool value) async {
    enabled = value;
    writes += 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('SmsCaptureSwitch called ${invocation.memberName}');
}

void main() {
  late _Settings settings;
  late int listenerRegistrations;
  late int batteryRequests;

  setUp(() {
    settings = _Settings();
    listenerRegistrations = 0;
    batteryRequests = 0;
  });

  SmsCaptureSwitch build({bool permissionGranted = true, bool android = true}) {
    return SmsCaptureSwitch(
      settings: settings,
      requestSmsPermission: () async => permissionGranted,
      requestBatteryExemption: () async => batteryRequests += 1,
      startListening: () => listenerRegistrations += 1,
      isAndroid: android,
    );
  }

  group('turning it on', () {
    test('asks for the permission, listens, and remembers', () async {
      final smsCapture = build();

      expect(await smsCapture.turnOn(), SmsCaptureActivation.enabled);

      expect(listenerRegistrations, 1);
      expect(batteryRequests, 1);
      expect(settings.enabled, isTrue);
      expect(smsCapture.isListening, isTrue);
    });

    test('a refused permission turns nothing on', () async {
      final smsCapture = build(permissionGranted: false);

      expect(
        await smsCapture.turnOn(),
        SmsCaptureActivation.smsPermissionRefused,
      );

      // Not stored, so the toggle cannot sit on with no way to receive a
      // message, and no listener was left behind either.
      expect(settings.writes, 0);
      expect(settings.enabled, isFalse);
      expect(listenerRegistrations, 0);
      expect(smsCapture.isListening, isFalse);
    });

    test('does not ask iOS for an Android battery exemption', () async {
      final smsCapture = build(android: false);

      await smsCapture.turnOn();

      expect(batteryRequests, 0);
      expect(settings.enabled, isTrue);
    });
  });

  group('off and on again', () {
    test('registers the listener once, not twice', () async {
      final smsCapture = build();

      await smsCapture.turnOn();
      await smsCapture.turnOff();
      await smsCapture.turnOn();

      // another_telephony gives no way to remove a listener, so a second
      // registration would have every message handled twice — and a
      // duplicate transaction is something a person has to find in their
      // own history to undo.
      expect(listenerRegistrations, 1);
      expect(settings.enabled, isTrue);
    });

    test('turning it off stores the switch', () async {
      final smsCapture = build();
      await smsCapture.turnOn();

      await smsCapture.turnOff();

      // The platform receiver outlives the toggle, so the stored switch is
      // the whole of "off": SmsAutoCaptureService.handleIncomingSms reads it
      // before it reads anything else.
      expect(settings.enabled, isFalse);
    });
  });

  group('a cold start', () {
    test('re-registers the listener when capture was left on', () {
      settings.enabled = true;
      final smsCapture = build();

      smsCapture.restoreOnLaunch();

      // The registration does not survive a process restart; only the
      // stored switch does.
      expect(listenerRegistrations, 1);
      expect(smsCapture.isListening, isTrue);
    });

    test('and leaves it alone when capture was off', () {
      settings.enabled = false;
      final smsCapture = build();

      smsCapture.restoreOnLaunch();

      expect(listenerRegistrations, 0);
      expect(smsCapture.isListening, isFalse);
    });

    test('twice in one process still registers once', () {
      settings.enabled = true;
      final smsCapture = build();

      smsCapture.restoreOnLaunch();
      smsCapture.restoreOnLaunch();

      expect(listenerRegistrations, 1);
    });
  });
}
