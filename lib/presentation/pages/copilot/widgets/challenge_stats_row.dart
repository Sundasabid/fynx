import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/theme_surfaces.dart';

/// Totals across every challenge the account has ever been given.
class ChallengeStatsRow extends StatelessWidget {
  const ChallengeStatsRow({
    required this.total,
    required this.completed,
    super.key,
  });

  final int total;
  final int completed;

  /// Whole percent of challenges finished; 0 when there are none, rather
  /// than a division by zero.
  int get successRate => total == 0 ? 0 : (completed / total * 100).round();

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatCard(
            label: 'Total',
            value: '$total',
            icon: Icons.emoji_events_rounded,
          ),
          const SizedBox(width: 12),
          _StatCard(
            label: 'Completed',
            value: '$completed',
            icon: Icons.check_circle_rounded,
            color: AppColors.neon,
          ),
          const SizedBox(width: 12),
          _StatCard(
            label: 'Success',
            value: '$successRate%',
            icon: Icons.auto_graph_rounded,
            color: AppColors.warning,
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 4),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: color ?? Colors.grey),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
