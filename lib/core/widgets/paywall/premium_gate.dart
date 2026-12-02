import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../presentation/bloc/auth/auth_bloc.dart';
import '../../../presentation/pages/subscription_upgrade/upgrade_to_pro_page.dart';
import '../penny_primary_button.dart';

/// Wraps a paid-tier feature. Renders [child] for premium users; otherwise
/// shows an upgrade prompt instead. This is a UX convenience only — the
/// actual entitlement is enforced server-side (Firestore rules reject any
/// client write to `subscriptionTier`, and it's only ever set by the
/// `safepay-webhook` Edge Function after a verified payment), so this gate
/// existing or not never changes what a user can actually read or write.
class PremiumGate extends StatelessWidget {
  final Widget child;
  final String featureName;

  const PremiumGate({super.key, required this.child, required this.featureName});

  @override
  Widget build(BuildContext context) {
    final isPremium = context.select<AuthBloc, bool>((bloc) => bloc.state.user.isPremium);
    if (isPremium) return child;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.neon.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    size: 48,
                    color: AppColors.neon,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Fynx Premium',
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '$featureName is a premium feature. Upgrade to unlock it.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isDark ? AppColors.textOnDarkMuted : AppColors.textOnLightMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                PennyPrimaryButton(
                  text: 'Upgrade to Premium',
                  leadingIcon: Icons.workspace_premium_rounded,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const UpgradeToProPage()),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
