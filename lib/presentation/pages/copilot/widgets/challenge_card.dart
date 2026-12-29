import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/theme_surfaces.dart';
import '../../../../domain/entities/penny_challenge.dart';

class ChallengeCard extends StatelessWidget {
  final PennyChallenge? challenge;
  final bool isLoading;
  final VoidCallback onAccept;
  final VoidCallback onComplete;
  final VoidCallback onGenerate;

  const ChallengeCard({
    super.key,
    this.challenge,
    this.isLoading = false,
    required this.onAccept,
    required this.onComplete,
    required this.onGenerate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (isLoading) {
      return _buildShell(
        theme,
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(
              color: AppColors.neon,
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }

    if (challenge == null) {
      return _buildShell(
        theme,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                Icons.emoji_events_rounded,
                color: AppColors.neon.withValues(alpha: 0.5),
                size: 40,
              ),
              const SizedBox(height: 16),
              Text(
                'Ready for a challenge?',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: isDark ? Colors.white : AppColors.textOnLight,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Fynx will create a personalized savings goal for your week.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onGenerate,
                  child: const Text(
                    'Generate Challenge',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final c = challenge!;
    return _buildShell(
      theme,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  c.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.emoji_events_rounded,
                  color: c.isCompleted ? AppColors.neon : AppColors.warning,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    c.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : AppColors.textOnLight,
                    ),
                  ),
                ),
                if (c.isCompleted)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.neon.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'DONE',
                      style: TextStyle(
                        color: AppColors.neon,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.description,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: isDark
                          ? AppColors.textOnDarkMuted
                          : AppColors.textOnLightMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (c.isAccepted || c.isCompleted)
                  TextButton(
                    onPressed: () => context.push(Routes.challenges),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Details',
                          style: TextStyle(
                            color: AppColors.neon,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.neon,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            if (!c.isAccepted && !c.isCompleted)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: onAccept,
                      child: const Text(
                        'Accept Challenge',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: onGenerate,
                    child: const Icon(Icons.refresh_rounded, size: 20),
                  ),
                ],
              )
            else if (c.isAccepted && !c.isCompleted)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onComplete,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.neon, width: 2),
                  ),
                  icon: const Icon(
                    Icons.check_rounded,
                    color: AppColors.neon,
                    size: 20,
                  ),
                  label: const Text(
                    'Mark as Complete',
                    style: TextStyle(
                      color: AppColors.neon,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onGenerate,
                  child: const Text(
                    'Get New Challenge',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildShell(ThemeData theme, {required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor),
      ),
      child: child,
    );
  }
}
