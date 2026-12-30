import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:permission_handler/permission_handler.dart';

/// Opens the manufacturer's "autostart" / background-activity allow-list.
///
/// MIUI (Xiaomi), ColorOS (Oppo/Realme), FuntouchOS (Vivo/iQOO), iQOO's own
/// and EMUI (Huawei) each hide that list behind a settings screen of their
/// own with no shared public API, and without it the SMS broadcast never
/// reaches the app once it is not in the foreground. There is no reliable
/// way to know which screen applies without another device-info dependency,
/// so each known one is tried in turn: launching an intent for a component
/// that is not installed throws, which is caught, rather than quietly
/// landing on the wrong screen.
///
/// This lived in the Settings screen's State. It is platform work, not UI
/// (CLAUDE.md never-ignore rule 3), and the screen only needs to be able to
/// ask for it.
class OemAutostartSettings {
  const OemAutostartSettings();

  /// Package and activity of each known allow-list screen, most common
  /// first. Visible so a test can assert the list rather than the launch.
  static const List<(String package, String component)> candidates = [
    (
      'com.miui.securitycenter',
      'com.miui.permcenter.autostart.AutoStartManagementActivity',
    ),
    (
      'com.coloros.safecenter',
      'com.coloros.safecenter.permission.startup.StartupAppListActivity',
    ),
    (
      'com.coloros.safecenter',
      'com.coloros.safecenter.startupapp.StartupAppListActivity',
    ),
    (
      'com.vivo.permissionmanager',
      'com.vivo.permissionmanager.activity.BgStartUpManagerActivity',
    ),
    (
      'com.iqoo.secure',
      'com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity',
    ),
    (
      'com.huawei.systemmanager',
      'com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity',
    ),
  ];

  /// Opens the first allow-list screen this device has, or the app's own
  /// system settings page if it has none — stock Android, Samsung, Pixel.
  ///
  /// Does nothing on iOS, which has no such list.
  Future<void> open() async {
    if (!Platform.isAndroid) return;

    for (final (package, component) in candidates) {
      try {
        await AndroidIntent(
          action: 'android.intent.action.MAIN',
          package: package,
          componentName: component,
          flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
        ).launch();
        return;
      } catch (_) {
        // Not this device's manufacturer — try the next.
      }
    }

    await openAppSettings();
  }
}
