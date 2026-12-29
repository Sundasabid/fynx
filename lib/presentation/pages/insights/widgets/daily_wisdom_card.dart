import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../config/themes/theme_surfaces.dart';

import 'note_shimmer.dart';

/// The hero card at the top of the insights screen: one line of advice from
/// the model, or a shimmer while it is being fetched.
///
/// Lifted out of [InsightsPage], which was 569 lines (audit M9).
class DailyWisdomCard extends StatelessWidget {
  const DailyWisdomCard({
    super.key,
    required this.tip,
    required this.isLoading,
  });

  /// Null until the day's tip arrives; a default stands in after that.
  final String? tip;
  final bool isLoading;

  static const String _fallback =
      'Small savings today lead to big freedom tomorrow. Focus on the habits '
      'that build your future.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.neon.withValues(alpha: 0.4),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.neon.withValues(alpha: 0.1),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.neon,
                size: AppIconSize.md,
              ),
              const SizedBox(width: AppSpacing.sm),
              // Flexible: a bare Text in a Row takes its full single-line
              // width and runs off the card at a large font (audit M12).
              const Flexible(
                child: Text(
                  'DAILY FINANCIAL WISDOM',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.neon,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (isLoading && tip == null)
            const NoteShimmer()
          else
            Text(
              '"${tip ?? _fallback}"',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontStyle: FontStyle.italic,
                height: 1.5,
                color: isDark ? Colors.white : AppColors.textOnLight,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            '— Fynx AI',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.neon,
            ),
          ),
        ],
      ),
    );
  }
}
