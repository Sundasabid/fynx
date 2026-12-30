import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/pages/settings/widgets/setting_section.dart';
import 'package:penny/presentation/pages/settings/widgets/setting_tile.dart';
import 'package:penny/presentation/pages/settings/widgets/toggle_setting_tile.dart';
import 'package:penny/presentation/bloc/theme/theme_bloc.dart';
import 'package:penny/presentation/bloc/theme/theme_event.dart';
import 'package:penny/domain/repositories/auth_repository.dart';
import 'package:penny/core/widgets/penny_icon_button.dart';
import 'package:penny/core/widgets/penny_primary_button.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:another_telephony/telephony.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../data/services/sms_auto_capture_service.dart';
import 'widgets/sms_capture_mode_tile.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/presentation/bloc/account/account_actions_cubit.dart';
import 'package:penny/presentation/bloc/account/account_actions_state.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Page-scoped, not global: only this screen and Edit Profile ask for
    // these, and nothing else should be holding one open (audit M15).
    return BlocProvider<AccountActionsCubit>(
      create: (_) =>
          AccountActionsCubit(authRepository: context.read<AuthRepository>()),
      child: const _SettingsView(),
    );
  }
}

class _SettingsView extends StatefulWidget {
  const _SettingsView();

  @override
  State<_SettingsView> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsView> {
  // Server-backed switches live on the user, read from auth state; only
  // the device-local one is held here (audit H11).
  bool smsAutoCaptureEnabled = false;

  /// What a captured message should do once the parser has read it. Only
  /// asked about while capture is on (audit M14).
  SmsCaptureMode smsCaptureMode = SmsCaptureMode.askFirst;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    smsAutoCaptureEnabled = settings.isSmsAutoCaptureEnabled();
    smsCaptureMode = settings.getSmsCaptureMode();
  }

  Future<void> _onCaptureModeChanged(SmsCaptureMode mode) async {
    if (mode == smsCaptureMode) return;
    setState(() => smsCaptureMode = mode);
    await context.read<SettingsService>().setSmsCaptureMode(mode);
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
        AppToast.warning(
          context,
          'SMS permission is needed for automatic capture.',
        );
      }
      return;
    }

    Telephony.instance.listenIncomingSms(
      onNewMessage: (message) => SmsAutoCaptureService.handleIncomingSms(
        message.address,
        message.body,
      ),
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

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final userEmail = context.read<AuthBloc>().state.user.email;

    final confirmed = await showDialog<bool>(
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
          // The dialog collects a yes and nothing else. Sending the
          // request is the page's job, through the cubit: a dialog's
          // onPressed awaiting a repository is an API call inside a
          // widget (never-ignore rules 3 and 4).
          PennyPrimaryButton(
            text: 'Send Reset Link',
            fullWidth: false,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await context.read<AccountActionsCubit>().sendPasswordReset(userEmail);
  }

  /// What an account action came back with, said once rather than at each
  /// of the three call sites.
  void _onAccountAction(BuildContext context, AccountActionsState state) {
    switch (state.status) {
      case AccountActionStatus.done:
        switch (state.action) {
          case AccountAction.passwordReset:
            AppToast.success(context, 'Reset link sent! (Check spam folder)');
          case AccountAction.revokeSessions:
            // This device included, so there is nowhere to show a toast:
            // the session is already gone.
            context.read<AuthBloc>().add(AuthLogoutRequested());
            context.go(Routes.login);
          case AccountAction.emailChange:
          case null:
            break;
        }
      case AccountActionStatus.failed:
        // Only the mapped message reaches the user, never exception text
        // (audit H2).
        AppToast.error(context, state.errorMessage!);
      case AccountActionStatus.idle:
      case AccountActionStatus.working:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final user = context.select((AuthBloc bloc) => bloc.state.user);

    return BlocListener<AccountActionsCubit, AccountActionsState>(
      listener: _onAccountAction,
      child: Scaffold(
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
                      context.push(Routes.editProfile);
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
                      context.push(Routes.categories);
                    },
                  ),
                  SettingTile(
                    icon: Icons.account_balance_wallet_rounded,
                    title: 'Financial Profile',
                    subtitle: 'Income, Currency',
                    onTap: () {
                      context.push(Routes.financialProfile);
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
                    value: user.preferences.autoScanReceipts,
                    onChanged: (val) => context.read<AuthBloc>().add(
                      AuthPreferencesUpdated(autoScanReceipts: val),
                    ),
                  ),
                  ToggleSettingTile(
                    icon: Icons.sms_rounded,
                    title: 'Automatic SMS Capture',
                    subtitle: 'Read bank and wallet transaction messages',
                    value: smsAutoCaptureEnabled,
                    onChanged: _onSmsAutoCaptureToggled,
                  ),
                  if (smsAutoCaptureEnabled)
                    SmsCaptureModeTile(
                      mode: smsCaptureMode,
                      onChanged: _onCaptureModeChanged,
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
                      context.push(
                        Routes.comingSoon,
                        extra: const ComingSoonArgs(
                          title: 'Payment Methods',
                          subtitle: 'Manage your payment methods',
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
                    // ThemeBloc already persists this through SettingsService;
                    // it was also written to the user document, which left the
                    // same setting in two places (CLAUDE.md §3).
                    onChanged: (_) =>
                        context.read<ThemeBloc>().add(ToggleThemeRequested()),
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
                      context.push(Routes.currency);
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
                      context.push(Routes.terms);
                    },
                  ),
                  SettingTile(
                    icon: Icons.phonelink_erase_rounded,
                    title: 'Log Out of All Devices',
                    onTap: () => _showRevokeSessionsDialog(context),
                    textColor: AppColors.danger,
                    iconBackgroundColor: AppColors.danger.withValues(
                      alpha: 0.1,
                    ),
                    iconColor: AppColors.danger,
                  ),
                  SettingTile(
                    icon: Icons.logout_rounded,
                    title: 'Log Out',
                    onTap: () => _showLogoutDialog(context),
                    textColor: AppColors.danger,
                    iconBackgroundColor: AppColors.danger.withValues(
                      alpha: 0.1,
                    ),
                    iconColor: AppColors.danger,
                  ),
                ],
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRevokeSessionsDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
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
            onPressed: () => Navigator.pop(dialogContext, true),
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

    if (confirmed != true || !context.mounted) return;
    await context.read<AccountActionsCubit>().revokeAllSessions();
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
              context.go(Routes.login);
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
