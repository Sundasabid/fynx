import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// One labelled row of the Radar form: icon, label above, control below.
///
/// A widget class rather than a `Widget _buildField(...)` helper, so Flutter
/// can rebuild one row without the other four (CLAUDE.md §10).
class SubscriptionFieldRow extends StatelessWidget {
  const SubscriptionFieldRow({
    required this.icon,
    required this.label,
    required this.child,
    super.key,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.neon.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Icon(icon, color: AppColors.neon, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: (isDark ? Colors.white : Colors.black).withValues(
                      alpha: 0.4,
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The hairline between two [SubscriptionFieldRow]s.
class SubscriptionFieldDivider extends StatelessWidget {
  const SubscriptionFieldDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Divider(
        color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
        height: 1,
      ),
    );
  }
}
