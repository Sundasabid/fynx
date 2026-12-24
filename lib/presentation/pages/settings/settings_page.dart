import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/error/result.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/pages/settings/widgets/setting_section.dart';
import 'package:penny/presentation/pages/settings/widgets/setting_tile.dart';
import 'package:penny/presentation/pages/settings/widgets/toggle_setting_tile.dart';
import 'package:penny/core/widgets/coming_soon_page.dart';
import 'package:penny/presentation/pages/settings/terms_privacy_page.dart';
import 'package:penny/presentation/bloc/theme/theme_bloc.dart';
import 'package:penny/presentation/bloc/theme/theme_event.dart';
import 'package:penny/main.dart';
import 'package:penny/presentation/pages/auth/login_page.dart';
import 'package:penny/presentation/pages/settings/category_tabs_page.dart';
import 'package:penny/presentation/pages/settings/financial_profile_page.dart';
import 'package:penny/presentation/pages/settings/currency_settings_page.dart';
import 'package:penny/presentation/pages/profile/edit_profile_page.dart';
import 'package:penny/domain/repositories/auth_repository.dart';
import 'package:penny/core/widgets/penny_icon_button.dart';
import 'package:penny/core/widgets/penny_primary_button.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:another_telephony/telephony.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../data/services/sms_auto_capture_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool autoScanReceipts = true;
  bool pushNotifications = true;
  bool emailReports = false;
  bool smsAutoCaptureEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadUserPreferences();
    smsAutoCaptureEnabled = context.read<SettingsService>().isSmsAutoCaptureEnabled();
  }

  Future<void> _onSmsAutoCaptureToggled(bool enable) async {
    final settings = context.read<SettingsService>();
    if (!enable) {
      setState(() => smsAutoCaptureEnabled = false);
      await settings.setSmsAutoCaptureEnabled(false);
      return;
    }

    final status = await Permission.sms.request();
    if (!status.isGranted) {
      if (mounted) {
        AppToast.warning(context, 'SMS permission is needed for automatic capture.');
      }
      return;
    }

    Telephony.instance.listenIncomingSms(
      onNewMessage: (message) =>
          SmsAutoCaptureService.handleIncomingSms(message.address, message.body),
      onBackgroundMessage: smsBackgroundMessageHandler,
    );

    // Doze/App Standby can otherwise delay or drop the background SMS
    // broadcast — this is the standard Android exemption dialog, separate
    // from (and in addition to) the OEM-specific autostart screen below.
    if (Platform.isAndroid) {
      final batteryStatus = await Permission.ignoreBatteryOptimizations.status;
      if (!batteryStatus.isGranted) {
        await Permission.ignoreBatteryOptimizations.request();
      }
    }

    setState(() => smsAutoCaptureEnabled = true);
    await settings.setSmsAutoCaptureEnabled(true);
    if (mounted) {
      AppToast.success(context, 'Automatic SMS capture enabled.');
    }
  }

  /// MIUI (Xiaomi), ColorOS (Oppo/Realme) and FuntouchOS (Vivo/iQOO) each
  /// hide their "autostart"/background-activity allow-list behind a
  /// manufacturer-specific settings screen with no shared public API, and
  /// without it the SMS broadcast never reaches the app once it's not in
  /// the foreground. There's no reliable way to know which OEM screen
  /// applies without an extra device-info dependency, so this tries each
  /// known one in turn — launching an intent for a component that isn't
  /// installed throws (caught below) rather than silently landing on the
  /// wrong screen, so attempting them blindly is safe.
  Future<void> _openBackgroundPermissionSettings() async {
    if (!Platform.isAndroid) return;

    const candidates = [
      ('com.miui.securitycenter', 'com.miui.permcenter.autostart.AutoStartManagementActivity'),
      ('com.coloros.safecenter', 'com.coloros.safecenter.permission.startup.StartupAppListActivity'),
      ('com.coloros.safecenter', 'com.coloros.safecenter.startupapp.StartupAppListActivity'),
      ('com.vivo.permissionmanager', 'com.vivo.permissionmanager.activity.BgStartUpManagerActivity'),
      ('com.iqoo.secure', 'com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity'),
      ('com.huawei.systemmanager', 'com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity'),
    ];

    for (final (package, componentName) in candidates) {
      try {
        await AndroidIntent(
          action: 'android.intent.action.MAIN',
          package: package,
          componentName: componentName,
          flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
        ).launch();
        return;
      } catch (_) {
        // Not this device's manufacturer — try the next candidate.
      }
    }

    // No known OEM screen matched (stock Android, Samsung, Pixel, etc.) —
    // the app's own system settings page is the best fallback available.
    await openAppSettings();
  }

  Future<void> _loadUserPreferences() async {
    final authState = context.read<AuthBloc>().state;
    final userId = authState.user.id;
    if (userId.isEmpty) return;

    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        final prefs = doc.data()?['preferences'] as Map<String, dynamic>?;
        if (prefs != null && mounted) {
          setState(() {
            autoScanReceipts = prefs['autoScanReceipts'] ?? true;
            pushNotifications = prefs['pushNotifications'] ?? true;
            emailReports = prefs['emailReports'] ?? false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading preferences: $e');
    }
  }

  Future<void> _updatePreference(String key, dynamic value) async {
    final authState = context.read<AuthBloc>().state;
    final userId = authState.user.id;
    if (userId.isEmpty) return;

    try {
      await _firestore.collection('users').doc(userId).update({
        'preferences.$key': value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error updating preference: $e');
    }
  }

  void _showChangePasswordDialog(BuildContext context) {
    final userEmail = context.read<AuthBloc>().state.user.email;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardTheme.color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Change Password',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'A password reset link will be sent to your registered email:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            Text(
              userEmail,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.neon,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Please follow the instructions in the email to securely update your password.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          PennyPrimaryButton(
            text: 'Send Reset Link',
            fullWidth: false,
            onPressed: () async {
              final authRepo = context.read<AuthRepository>();
              final result = await authRepo.sendPasswordResetEmail(userEmail);
              if (!context.mounted) return;

              // Only the mapped message reaches the user, never exception
              // text (audit H2).
              if (result case Err(:final failure)) {
                AppToast.error(context, failure.userMessage);
                return;
              }

              Navigator.pop(context);
              AppToast.success(context, 'Reset link sent! (Check spam folder)');
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final user = context.select((AuthBloc bloc) => bloc.state.user);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: const PennyBackButton(),
        title: Text(
          'Settings',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            SettingSection(
              title: 'ACCOUNT & SECURITY',
              children: [
                SettingTile(
                  icon: Icons.person_rounded,
                  title: 'Edit Profile',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const EditProfilePage(),
                      ),
                    );
                  },
                ),
                SettingTile(
                  icon: Icons.lock_rounded,
                  title: 'Change Password',
                  onTap: () => _showChangePasswordDialog(context),
                ),
              ],
            ),

            SettingSection(
              title: 'MASTER DATA',
              children: [
                SettingTile(
                  icon: Icons.category_rounded,
                  title: 'Categories',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CategoryTabsPage(),
                      ),
                    );
                  },
                ),
                SettingTile(
                  icon: Icons.account_balance_wallet_rounded,
                  title: 'Financial Profile',
                  subtitle: 'Income, Currency',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const FinancialProfilePage(),
                      ),
                    );
                  },
                ),
              ],
            ),

            SettingSection(
              title: 'RECEIPTS & EXPENSES',
              children: [
                ToggleSettingTile(
                  icon: Icons.camera_alt_rounded,
                  title: 'Auto-Scan Receipts',
                  value: autoScanReceipts,
                  onChanged: (val) {
                    setState(() => autoScanReceipts = val);
                    _updatePreference('autoScanReceipts', val);
                  },
                ),
                ToggleSettingTile(
                  icon: Icons.sms_rounded,
                  title: 'Automatic SMS Capture',
                  subtitle: 'Auto-log bank/wallet transaction SMS',
                  value: smsAutoCaptureEnabled,
                  onChanged: _onSmsAutoCaptureToggled,
                ),
                SettingTile(
                  icon: Icons.battery_alert_rounded,
                  title: 'Fix Background Permissions',
                  subtitle:
                      'Xiaomi/Oppo/Vivo phones block SMS capture unless allowed here',
                  onTap: _openBackgroundPermissionSettings,
                ),
                SettingTile(
                  icon: Icons.credit_card_rounded,
                  title: 'Payment Methods',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ComingSoonPage(
                          title: 'Payment Methods',
                          subtitle: 'Manage your payment methods',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),

            SettingSection(
              title: 'PREFERENCES',
              children: [
                ToggleSettingTile(
                  icon: Icons.dark_mode_rounded,
                  title: 'Dark Mode',
                  value:
                      context.watch<ThemeBloc>().state.themeMode ==
                      ThemeMode.dark,
                  onChanged: (val) {
                    context.read<ThemeBloc>().add(ToggleThemeRequested());
                    _updatePreference('darkMode', val);
                  },
                ),
                SettingTile(
                  icon: Icons.public_rounded,
                  title: 'Currency',
                  trailing: Text(
                    user.currency ?? 'PKR',
                    style: TextStyle(
                      color: isDark ? AppColors.neon : theme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CurrencySettingsPage(),
                      ),
                    );
                  },
                ),
              ],
            ),

            SettingSection(
              title: 'ABOUT',
              children: [
                SettingTile(
                  icon: Icons.description_rounded,
                  title: 'Terms & Privacy',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TermsAndPrivacyPage(),
                      ),
                    );
                  },
                ),
                SettingTile(
                  icon: Icons.phonelink_erase_rounded,
                  title: 'Log Out of All Devices',
                  onTap: () => _showRevokeSessionsDialog(context),
                  textColor: AppColors.danger,
                  iconBackgroundColor: AppColors.danger.withValues(alpha: 0.1),
                  iconColor: AppColors.danger,
                ),
                SettingTile(
                  icon: Icons.logout_rounded,
                  title: 'Log Out',
                  onTap: () => _showLogoutDialog(context),
                  textColor: AppColors.danger,
                  iconBackgroundColor: AppColors.danger.withValues(alpha: 0.1),
                  iconColor: AppColors.danger,
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  void _showRevokeSessionsDialog(BuildContext context) {
    final authRepo = context.read<AuthRepository>();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).cardTheme.color,
        title: const Text(
          'Log Out of All Devices',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'This signs you out everywhere — this device included. '
          "Use it if you think someone else has access to your account.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              if (await authRepo.revokeAllSessions() case Err(:final failure)) {
                if (context.mounted) {
                  AppToast.show(
                    context,
                    failure.userMessage,
                    type: AppToastType.error,
                  );
                }
                return;
              }
              if (!context.mounted) return;
              context.read<AuthBloc>().add(AuthLogoutRequested());
              navigatorKey.currentState?.pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text(
              'Log Out Everywhere',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).cardTheme.color,
        title: const Text(
          'Log Out',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<AuthBloc>().add(AuthLogoutRequested());
              navigatorKey.currentState?.pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text(
              'Log Out',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
