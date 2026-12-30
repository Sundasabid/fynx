import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../core/services/settings_service.dart';
import '../../../bloc/auth/auth_bloc.dart';
import '../../../bloc/auth/auth_event.dart';
import '../../../bloc/theme/theme_bloc.dart';
import '../../../bloc/theme/theme_event.dart';
import 'setting_section.dart';
import 'setting_tile.dart';
import 'sms_capture_mode_tile.dart';
import 'toggle_setting_tile.dart';

/// The five groups of settings.
///
/// They were 180 lines inside the screen's `build`, well past the ~80 the
/// house style allows (CLAUDE.md §10, audit M9). As separate widgets, a
/// change in one — the SMS mode tile appearing, the theme switch flipping —
/// rebuilds only that group.
class AccountSecuritySection extends StatelessWidget {
  const AccountSecuritySection({super.key, required this.onChangePassword});

  final VoidCallback onChangePassword;

  @override
  Widget build(BuildContext context) {
    return SettingSection(
      title: 'ACCOUNT & SECURITY',
      children: [
        SettingTile(
          icon: Icons.person_rounded,
          title: 'Edit Profile',
          onTap: () => context.push(Routes.editProfile),
        ),
        SettingTile(
          icon: Icons.lock_rounded,
          title: 'Change Password',
          onTap: onChangePassword,
        ),
      ],
    );
  }
}

class MasterDataSection extends StatelessWidget {
  const MasterDataSection({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingSection(
      title: 'MASTER DATA',
      children: [
        SettingTile(
          icon: Icons.category_rounded,
          title: 'Categories',
          onTap: () => context.push(Routes.categories),
        ),
        SettingTile(
          icon: Icons.account_balance_wallet_rounded,
          title: 'Financial Profile',
          subtitle: 'Income, Currency',
          onTap: () => context.push(Routes.financialProfile),
        ),
      ],
    );
  }
}

class ReceiptsExpensesSection extends StatelessWidget {
  const ReceiptsExpensesSection({
    super.key,
    required this.autoScanReceipts,
    required this.smsCaptureEnabled,
    required this.smsCaptureMode,
    required this.onSmsCaptureToggled,
    required this.onSmsCaptureModeChanged,
    required this.onFixBackgroundPermissions,
  });

  final bool autoScanReceipts;
  final bool smsCaptureEnabled;
  final SmsCaptureMode smsCaptureMode;
  final ValueChanged<bool> onSmsCaptureToggled;
  final ValueChanged<SmsCaptureMode> onSmsCaptureModeChanged;
  final VoidCallback onFixBackgroundPermissions;

  @override
  Widget build(BuildContext context) {
    return SettingSection(
      title: 'RECEIPTS & EXPENSES',
      children: [
        ToggleSettingTile(
          icon: Icons.camera_alt_rounded,
          title: 'Auto-Scan Receipts',
          value: autoScanReceipts,
          onChanged: (value) => context.read<AuthBloc>().add(
            AuthPreferencesUpdated(autoScanReceipts: value),
          ),
        ),
        ToggleSettingTile(
          icon: Icons.sms_rounded,
          title: 'Automatic SMS Capture',
          subtitle: 'Read bank and wallet transaction messages',
          value: smsCaptureEnabled,
          onChanged: onSmsCaptureToggled,
        ),
        // Only worth asking once capture is on.
        if (smsCaptureEnabled)
          SmsCaptureModeTile(
            mode: smsCaptureMode,
            onChanged: onSmsCaptureModeChanged,
          ),
        SettingTile(
          icon: Icons.battery_alert_rounded,
          title: 'Fix Background Permissions',
          subtitle:
              'Xiaomi/Oppo/Vivo phones block SMS capture unless allowed here',
          onTap: onFixBackgroundPermissions,
        ),
        SettingTile(
          icon: Icons.credit_card_rounded,
          title: 'Payment Methods',
          onTap: () => context.push(
            Routes.comingSoon,
            extra: const ComingSoonArgs(
              title: 'Payment Methods',
              subtitle: 'Manage your payment methods',
            ),
          ),
        ),
      ],
    );
  }
}

class PreferencesSection extends StatelessWidget {
  const PreferencesSection({super.key, required this.currency});

  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SettingSection(
      title: 'PREFERENCES',
      children: [
        ToggleSettingTile(
          icon: Icons.dark_mode_rounded,
          title: 'Dark Mode',
          // The smallest piece of the bloc's state this needs, so the rest
          // of the screen is not rebuilt with it (CLAUDE.md §1).
          value: context.select(
            (ThemeBloc bloc) => bloc.state.themeMode == ThemeMode.dark,
          ),
          // ThemeBloc already persists this through SettingsService; it was
          // also written to the user document, which left the same setting
          // in two places (CLAUDE.md §3).
          onChanged: (_) =>
              context.read<ThemeBloc>().add(ToggleThemeRequested()),
        ),
        SettingTile(
          icon: Icons.public_rounded,
          title: 'Currency',
          trailing: Text(
            currency,
            style: TextStyle(
              color: isDark ? AppColors.neon : theme.primaryColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          onTap: () => context.push(Routes.currency),
        ),
      ],
    );
  }
}

class AboutSection extends StatelessWidget {
  const AboutSection({
    super.key,
    required this.onRevokeSessions,
    required this.onLogOut,
  });

  final VoidCallback onRevokeSessions;
  final VoidCallback onLogOut;

  @override
  Widget build(BuildContext context) {
    return SettingSection(
      title: 'ABOUT',
      children: [
        SettingTile(
          icon: Icons.description_rounded,
          title: 'Terms & Privacy',
          onTap: () => context.push(Routes.terms),
        ),
        _DangerTile(
          icon: Icons.phonelink_erase_rounded,
          title: 'Log Out of All Devices',
          onTap: onRevokeSessions,
        ),
        _DangerTile(
          icon: Icons.logout_rounded,
          title: 'Log Out',
          onTap: onLogOut,
        ),
      ],
    );
  }
}

/// A tile for something that cannot be undone, in the one danger colour.
class _DangerTile extends StatelessWidget {
  const _DangerTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SettingTile(
      icon: icon,
      title: title,
      onTap: onTap,
      textColor: AppColors.danger,
      iconBackgroundColor: AppColors.danger.withValues(alpha: 0.1),
      iconColor: AppColors.danger,
    );
  }
}
