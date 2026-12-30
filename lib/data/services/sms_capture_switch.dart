import 'dart:io';

import 'package:another_telephony/telephony.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/services/settings_service.dart';
import 'sms_auto_capture_service.dart';

/// What happened when automatic SMS capture was switched on.
enum SmsCaptureActivation {
  /// Capture is on and the listener is registered.
  enabled,

  /// The person refused the SMS permission, so nothing was turned on.
  smsPermissionRefused,
}

/// Turns automatic SMS capture on and off.
///
/// This was fifty lines inside the Settings screen's State: a runtime
/// permission request, a platform listener registration, a second permission
/// request and two writes to [SettingsService], all from a widget
/// (CLAUDE.md never-ignore rule 3). None of it could be tested.
///
/// The platform calls are injectable so a test can drive the sequence
/// without a device. The defaults are the real ones.
class SmsCaptureSwitch {
  SmsCaptureSwitch({
    required this._settings,
    Future<bool> Function()? requestSmsPermission,
    Future<void> Function()? requestBatteryExemption,
    void Function()? startListening,
    bool? isAndroid,
  }) : _requestSmsPermission = requestSmsPermission ?? _realSmsPermission,
       _requestBatteryExemption =
           requestBatteryExemption ?? _realBatteryExemption,
       _startListening = startListening ?? _realStartListening,
       _isAndroid = isAndroid ?? Platform.isAndroid;

  final SettingsService _settings;
  final Future<bool> Function() _requestSmsPermission;
  final Future<void> Function() _requestBatteryExemption;
  final void Function() _startListening;
  final bool _isAndroid;

  /// Whether the platform listener has already been registered in this
  /// process.
  ///
  /// Switching capture off and on again used to register a second listener,
  /// and `another_telephony` gives no way to remove one, so a single message
  /// would then be handled twice — and a duplicate transaction is the kind
  /// of mistake someone has to find in their own history to undo.
  bool get isListening => _listening;
  bool _listening = false;

  /// Switches capture on, asking for what it needs first.
  ///
  /// Nothing is persisted unless the SMS permission is granted, so the
  /// toggle cannot end up on with no way to receive a message.
  Future<SmsCaptureActivation> turnOn() async {
    if (!await _requestSmsPermission()) {
      return SmsCaptureActivation.smsPermissionRefused;
    }

    if (!_listening) {
      _startListening();
      _listening = true;
    }

    // Doze and App Standby can otherwise delay or drop the background SMS
    // broadcast. This is the standard Android exemption dialog, separate
    // from the OEM autostart screens.
    if (_isAndroid) await _requestBatteryExemption();

    await _settings.setSmsAutoCaptureEnabled(true);
    return SmsCaptureActivation.enabled;
  }

  /// Re-registers the listener on a cold start, if capture is on.
  ///
  /// The registration does not survive a process restart; only the stored
  /// switch does. `main` used to repeat the registration code for this,
  /// which left two copies of it and meant [isListening] did not know.
  void restoreOnLaunch() {
    if (!_settings.isSmsAutoCaptureEnabled()) return;
    if (_listening) return;
    _startListening();
    _listening = true;
  }

  /// Switches capture off.
  ///
  /// The listener itself cannot be removed — the platform receiver outlives
  /// the process, let alone the toggle — so this is the whole of it: the
  /// stored switch is what `SmsAutoCaptureService.handleIncomingSms` reads
  /// before it reads anything else.
  Future<void> turnOff() => _settings.setSmsAutoCaptureEnabled(false);

  static Future<bool> _realSmsPermission() async =>
      (await Permission.sms.request()).isGranted;

  static Future<void> _realBatteryExemption() async {
    final status = await Permission.ignoreBatteryOptimizations.status;
    if (!status.isGranted) {
      await Permission.ignoreBatteryOptimizations.request();
    }
  }

  static void _realStartListening() {
    Telephony.instance.listenIncomingSms(
      onNewMessage: (message) => SmsAutoCaptureService.handleIncomingSms(
        message.address,
        message.body,
      ),
      onBackgroundMessage: smsBackgroundMessageHandler,
    );
  }
}
