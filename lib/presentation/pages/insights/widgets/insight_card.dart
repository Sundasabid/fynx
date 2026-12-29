import 'package:flutter/material.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/insight.dart';
import '../../../../config/themes/app_colors.dart';

class InsightCard extends StatelessWidget {
  final InsightEntity insight;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  const InsightCard({
    super.key,
    required this.insight,
    this.onAction,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBorder : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: insight.priority == InsightPriority.high
              ? _getImpactColor(insight.impact).withValues(alpha: 0.5)
              : _getImpactColor(insight.impact).withValues(alpha: 0.3),
          width: insight.priority == InsightPriority.high ? 2 : 1,
        ),
        boxShadow: [
          if (insight.priority == InsightPriority.high)
            BoxShadow(
              color: _getImpactColor(insight.impact).withValues(alpha: 0.15),
              blurRadius: 15,
              spreadRadius: 2,
            )
          else
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _getImpactColor(insight.impact).withAlpha(30),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _getIconForType(insight.type),
                        color: _getImpactColor(insight.impact),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            insight.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : AppColors.textOnLight,
                            ),
                          ),
                          if (insight.category != null)
                            Text(
                              insight.category!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textOnLightMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  insight.description,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: isDark
                        ? AppColors.textOnDarkMuted
                        : AppColors.textOnLightMuted,
                  ),
                ),

                // --- SUBTLE BUT PROMINENT BUTTON ---
                if (insight.actionType != InsightActionType.none) ...[
                  const SizedBox(height: 16),
                  _buildActionButton(context, isDark),
                ],
              ],
            ),
          ),

          // --- DISMISS BUTTON (X) ---
          // An IconButton rather than a GestureDetector around a padded
          // circle: that was a 22x22 target with no spoken name, against the
          // 48x48 CLAUDE.md §11 asks for.
          //
          // The chip itself stays small. `MaterialTapTargetSize.padded` is
          // Flutter's own answer to this exact problem — it wraps the button
          // in a hit area at least 48x48 without changing a pixel of what is
          // painted — so the card does not grow a large grey disc in its
          // corner and the control is still easy to hit.
          Positioned(
            top: 6,
            right: 6,
            child: IconButton(
              tooltip: 'Dismiss this insight',
              onPressed: onDismiss,
              iconSize: 14,
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.05),
                shape: const CircleBorder(),
                foregroundColor: AppColors.textOnLightMuted,
                padding: EdgeInsets.zero,
                fixedSize: const Size(28, 28),
                minimumSize: const Size(28, 28),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(BuildContext context, bool isDark) {
    final color = _getImpactColor(insight.impact);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        // --- SOFT GLOW EFFECT ---
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.15),
            blurRadius: 8,
            spreadRadius: 1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: OutlinedButton(
        onPressed: onAction,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.5),
          backgroundColor: color.withValues(alpha: 0.05),
        ),
        child: Text(
          _getActionText(insight.actionType),
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  String _getActionText(InsightActionType type) {
    switch (type) {
      case InsightActionType.setBudget:
        return 'Adjust Budget';
      case InsightActionType.viewHistory:
        return 'Review Details';
      default:
        return 'Learn More';
    }
  }

  IconData _getIconForType(InsightType type) {
    switch (type) {
      case InsightType.velocity:
        return Icons.speed;
      case InsightType.anomaly:
        return Icons.warning_amber_rounded;
      case InsightType.trend:
        return Icons.trending_up_rounded;
      case InsightType.projection:
        return Icons.insights;
      default:
        return Icons.lightbulb_outline;
    }
  }

  Color _getImpactColor(InsightImpact impact) {
    switch (impact) {
      case InsightImpact.positive:
        return AppColors.neon;
      case InsightImpact.warning:
        return AppColors.danger;
      case InsightImpact.neutral:
        return AppColors.info;
    }
  }
}
