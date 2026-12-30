import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/widgets/penny_primary_button.dart';

/// The three confirmations the Settings screen asks for.
///
/// Each one collects a yes and nothing else, and hands it back. Carrying out
/// the answer is the screen's job, through its cubit: a dialog button that
/// awaits a repository is an API call inside a widget (CLAUDE.md never-ignore
/// rules 3 and 4), and it cannot show a spinner or stop a second tap.
///
/// They return `true` for yes and null for a dismissal, so a caller reads
/// `!= true` and has both cases.
abstract final class SettingsConfirmations {
  /// "A reset link will go to <address>."
  static Future<bool?> changePassword(BuildContext context, String email) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(dialogContext).cardTheme.color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Change Password',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'A password reset link will be sent to your registered '
                'email:',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 12),
              Text(
                email,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.neon,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Follow the instructions in the email to set a new one.',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          PennyPrimaryButton(
            text: 'Send Reset Link',
            fullWidth: false,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
  }

  /// "This signs you out everywhere, this device included."
  static Future<bool?> revokeAllSessions(BuildContext context) {
    return _danger(
      context,
      title: 'Log Out of All Devices',
      body:
          'This signs you out everywhere — this device included. Use it if '
          'you think someone else has access to your account.',
      confirmLabel: 'Log Out Everywhere',
    );
  }

  static Future<bool?> logOut(BuildContext context) {
    return _danger(
      context,
      title: 'Log Out',
      body: 'Are you sure you want to log out?',
      confirmLabel: 'Log Out',
    );
  }

  static Future<bool?> _danger(
    BuildContext context, {
    required String title,
    required String body,
    required String confirmLabel,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(dialogContext).cardTheme.color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              confirmLabel,
              style: const TextStyle(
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
