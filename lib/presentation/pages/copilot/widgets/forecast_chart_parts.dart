import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../config/themes/theme_surfaces.dart';

/// The card every part of the forecast sits in.
class ForecastCard extends StatelessWidget {
  const ForecastCard({required this.child, this.padding = 20, super.key});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
      ),
      child: child,
    );
  }
}

/// Shown until there are enough days in the month to forecast anything.
class ForecastEmpty extends StatelessWidget {
  const ForecastEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ForecastCard(
      padding: AppSpacing.xxl,
      child: Column(
        children: [
          Icon(
            Icons.show_chart_rounded,
            color: theme.dividerColor,
            size: AppIconSize.lg,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Not enough data for a forecast yet.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// The title and, when there is one, the month-end estimate beside it.
class ForecastHeader extends StatelessWidget {
  const ForecastHeader({required this.estimate, super.key});

  /// The already-formatted month-end figure, or null when there is none.
  final String? estimate;

  @override
  Widget build(BuildContext context) {
    final badge = estimate;

    // A Wrap, not a Row: at a large system font "SPENDING FORECAST" and the
    // estimate together are wider than a phone (audit M12).
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      children: [
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.show_chart_rounded,
              color: AppColors.neon,
              size: AppIconSize.dense,
            ),
            SizedBox(width: AppSpacing.sm),
            // Flexible, because at a 2x system font the title alone is wider
            // than a small phone and a Row cannot shrink a Text without it.
            Flexible(
              child: Text(
                'SPENDING FORECAST',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: AppColors.neon,
                ),
              ),
            ),
          ],
        ),
        if (badge != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.neon.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 4,
              ),
              child: Text(
                'Est. $badge',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neon,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Which line is which.
class ForecastLegend extends StatelessWidget {
  const ForecastLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.color;

    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      children: [
        _LegendDot(color: AppColors.neon, label: 'Actual Spend'),
        _LegendDot(color: muted ?? Colors.grey, label: 'Fynx Projection'),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// The sentence under the chart.
class ForecastNote extends StatelessWidget {
  const ForecastNote({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.neon.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_rounded,
            size: AppIconSize.dense,
            color: AppColors.neon,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
