import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

class SettingsService {
  static const String _settingsBoxName = 'settings';
  static const String _themeModeKey = 'theme_mode';
  static const String _lastEmailKey = 'last_email';
  static const String _currencyKey = 'currency';
  static const String _hasSeenOnboardingKey = 'has_seen_onboarding';
  static const String _smsAutoCaptureEnabledKey = 'sms_auto_capture_enabled';

  late Box _box;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox(_settingsBoxName);
    await _migrateLastEmailToSecureStorage();
  }

  /// One-off migration: the last-used login email used to be stored in
  /// plaintext in the Hive box. Move any existing value into secure
  /// (OS-keystore-backed) storage so existing installs don't lose their
  /// "remember me" prefill, then remove the old plaintext copy. Safe to call
  /// on every app start — it's a no-op once the Hive key is gone.
  Future<void> _migrateLastEmailToSecureStorage() async {
    if (!_box.containsKey(_lastEmailKey)) return;

    final legacyEmail = _box.get(_lastEmailKey) as String?;
    if (legacyEmail != null && legacyEmail.isNotEmpty) {
      await _secureStorage.write(key: _lastEmailKey, value: legacyEmail);
    }
    await _box.delete(_lastEmailKey);
  }

  // Theme Mode
  ThemeMode getThemeMode() {
    final index = _box.get(_themeModeKey, defaultValue: ThemeMode.system.index);
    return ThemeMode.values[index];
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _box.put(_themeModeKey, mode.index);
  }

  // Last Login Email — kept in secure (OS-keystore-backed) storage, not Hive,
  // since it's PII and Hive boxes are plain unencrypted files on disk.
  Future<String?> getLastEmail() {
    return _secureStorage.read(key: _lastEmailKey);
  }

  Future<void> setLastEmail(String email) async {
    await _secureStorage.write(key: _lastEmailKey, value: email);
  }

  // Currency
  String? getCurrency() {
    return _box.get(_currencyKey);
  }

  Future<void> setCurrency(String currency) async {
    await _box.put(_currencyKey, currency);
  }

  // Onboarding
  bool hasSeenOnboarding() {
    return _box.get(_hasSeenOnboardingKey, defaultValue: false);
  }

  Future<void> setHasSeenOnboarding(bool seen) async {
    await _box.put(_hasSeenOnboardingKey, seen);
  }

  // Automatic SMS transaction capture — off by default, deliberate opt-in
  // via a Settings toggle (not requested at launch) since it needs the
  // RECEIVE_SMS runtime permission.
  bool isSmsAutoCaptureEnabled() {
    return _box.get(_smsAutoCaptureEnabledKey, defaultValue: false);
  }

  Future<void> setSmsAutoCaptureEnabled(bool enabled) async {
    await _box.put(_smsAutoCaptureEnabledKey, enabled);
  }
}
