import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../domain/entities/insight.dart';
import '../../../bloc/insight/insight_bloc.dart';
import '../../../bloc/insight/insight_state.dart';

/// The bell in the top right, which glows while an insight needs attention.
///
/// Lifted out of [DashboardPage], which was 715 lines (audit M9).
class AlertsButton extends StatelessWidget {
  const AlertsButton({super.key});

  @override
  Widget build(BuildContext context) {
    // Only the one thing this button cares about, so a new coach note does
    // not rebuild it (CLAUDE.md §1).
    final hasAlerts = context.select<InsightBloc, bool>((bloc) {
      final state = bloc.state;
      return state is InsightLoaded &&
          state.visibleInsights.any((i) => i.priority == InsightPriority.high);
    });

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TweenAnimationBuilder<double>(
      duration: const Duration(seconds: 2),
      tween: Tween(begin: 0.0, end: hasAlerts ? 1.0 : 0.0),
      curve: Curves.easeInOutSine,
      builder: (context, value, child) {
        return Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C252E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasAlerts
                  ? AppColors.danger.withValues(alpha: 0.3 + (0.4 * value))
                  : (isDark
                        ? const Color(0xFF2E3A47)
                        : const Color(0xFFE2E8F0)),
              width: hasAlerts ? 2 : 1,
            ),
            boxShadow: [
              if (hasAlerts)
                BoxShadow(
                  color: AppColors.danger.withValues(alpha: 0.2 * value),
                  blurRadius: 10 * value,
                  spreadRadius: 2 * value,
                ),
              if (!isDark)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: child,
        );
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: IconButton(
              // The label carries what the red dot says, because colour
              // alone must not carry meaning (CLAUDE.md §11).
              tooltip: hasAlerts ? 'Insights, with new alerts' : 'Insights',
              icon: Icon(
                hasAlerts
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: hasAlerts
                    ? AppColors.danger
                    : (isDark ? Colors.white : const Color(0xFF0B1220)),
              ),
              onPressed: () => context.push(Routes.insights),
            ),
          ),
          if (hasAlerts)
            Positioned(
              right: 12,
              top: 12,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? const Color(0xFF1C252E) : Colors.white,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
