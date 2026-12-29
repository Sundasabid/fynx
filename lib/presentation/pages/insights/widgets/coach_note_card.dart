import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import 'note_shimmer.dart';

/// The model's read on the month, under the hero card.
///
/// Lifted out of [InsightsPage], which was 569 lines (audit M9).
class CoachNoteCard extends StatelessWidget {
  const CoachNoteCard({super.key, required this.note, required this.isLoading});

  final String? note;
  final bool isLoading;

  static const String _fallback =
      'Tracking your spending helps me find opportunities for you to save '
      'more.';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.5)
            : AppColors.neon.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? const Color(0xFF2E3A47)
              : AppColors.neon.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.psychology_rounded,
                color: AppColors.neon,
                size: AppIconSize.md,
              ),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Text(
                  "COACH'S PERSPECTIVE",
                  style: TextStyle(
                    color: AppColors.neon,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(AppColors.neon),
                    semanticsLabel: 'Fetching the coach note',
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (isLoading && (note == null || note!.isEmpty))
            const NoteShimmer()
          else
            Text(
              note ?? _fallback,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
        ],
      ),
    );
  }
}
