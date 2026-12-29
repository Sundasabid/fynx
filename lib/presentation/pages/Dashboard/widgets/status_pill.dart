import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// One of the small rounded chips beside the greeting: an icon, a figure and
/// a tap that goes somewhere.
///
/// Lifted out of [DashboardPage], which was 715 lines with both pills written
/// out twice in full (audit M9).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.icon,
    required this.label,
    required this.accent,
    required this.semanticLabel,
    required this.onTap,
    this.gradient,
  });

  final IconData icon;
  final String label;

  /// The border and icon colour.
  final Color accent;

  /// What a screen reader says. The chip reads "1,240" on its own, which is
  /// a number with no noun (CLAUDE.md §11).
  final String semanticLabel;

  final VoidCallback onTap;

  /// An optional fill. Falls back to a flat surface colour.
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        // The chip is about 28 high by design. The transparent padding around
        // it brings the hit area to 48 without changing a pixel of what is
        // painted (CLAUDE.md §11); before this it was a 28-high target with
        // no label at all.
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              gradient: gradient,
              color: gradient != null
                  ? null
                  : (isDark ? const Color(0xFF1E293B) : Colors.white),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.4 : 0.2),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: accent, size: 14),
                const SizedBox(width: 6),
                // The chip is a fixed shape beside a name that can be long,
                // so at a large system font the label shrinks rather than
                // running past the border (audit M12).
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : AppColors.textOnLight,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
