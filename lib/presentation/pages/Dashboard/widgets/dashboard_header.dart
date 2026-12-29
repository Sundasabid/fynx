import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../bloc/auth/auth_bloc.dart';
import '../../../bloc/vault/vault_bloc.dart';
import 'alerts_button.dart';
import 'status_pill.dart';

/// The greeting, the two status pills and the alerts bell.
///
/// Shown in every state of the screen, including while the transactions are
/// still loading and after they have failed: none of it depends on them, and
/// replacing the whole screen with a spinner would take the user's own name
/// off it (audit H8).
///
/// Lifted out of [DashboardPage], which was 715 lines (audit M9).
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Two narrow selectors rather than one watch of the whole user: a change
    // of currency or monthly income must not rebuild the header.
    final displayName = context.select<AuthBloc, String>((bloc) {
      final name = bloc.state.user.fullName;
      return (name != null && name.isNotEmpty) ? name : 'User';
    });
    final onyxPoints = context.select<AuthBloc, int>(
      (bloc) => bloc.state.user.onyxPoints,
    );
    final vaultCount = context.select<VaultBloc, int>(
      (bloc) => bloc.state.vaults.length,
    );

    return Row(
      children: [
        const _AvatarRing(),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    'Assalam-o-Alaikum',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.4,
                      ),
                      letterSpacing: 0.8,
                    ),
                  ),
                  // The two pills are Wrap children in their own right,
                  // not a nested Row: a Row took the width of both together
                  // and overflowed when the run was narrower than that
                  // (audit M12).
                  StatusPill(
                    icon: Icons.diamond_rounded,
                    label: '$onyxPoints',
                    accent: AppColors.neon,
                    semanticLabel: '$onyxPoints Onyx points. Open Onyx',
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? [
                              const Color(0xFF0F172A),
                              const Color(0xFF1E293B).withValues(alpha: 0.9),
                            ]
                          : [Colors.white, const Color(0xFFECEFF1)],
                    ),
                    onTap: () => context.push(Routes.onyx),
                  ),
                  StatusPill(
                    icon: Icons.shield_rounded,
                    label: vaultCount > 0 ? '$vaultCount Vaults' : 'Vault',
                    accent: Colors.orangeAccent,
                    semanticLabel: vaultCount > 0
                        ? '$vaultCount vaults. Open vaults'
                        : 'Open vaults',
                    onTap: () => context.push(Routes.vaults),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                displayName,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const AlertsButton(),
      ],
    );
  }
}

class _AvatarRing extends StatelessWidget {
  const _AvatarRing();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: 62,
      height: 62,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.neon.withValues(alpha: isDark ? 0.3 : 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.neon.withValues(alpha: isDark ? 0.1 : 0.05),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? AppColors.darkSurface2 : Colors.white,
          border: Border.all(color: AppColors.neon.withValues(alpha: 0.05)),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: const Icon(
          Icons.person_rounded,
          color: AppColors.neon,
          size: 34,
        ),
      ),
    );
  }
}
