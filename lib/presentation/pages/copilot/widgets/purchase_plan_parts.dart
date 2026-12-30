import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/theme_surfaces.dart';
import '../../../../core/money/money.dart';
import '../../../../domain/entities/savings_plan.dart';

class PlanTimeline extends StatelessWidget {
  const PlanTimeline({super.key, required this.plan});

  final SavingsPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: [
          // A Wrap, not a Row: at a large system font the label and the day
          // count together are wider than a small phone (CLAUDE.md §11).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              const Text(
                'Timeline Check',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              Text(
                _daysLabel(plan),
                style: TextStyle(
                  color: plan.isOverdue
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              // The share of the saving time that has gone, not a fixed
              // quarter.
              value: plan.elapsedFraction,
              minHeight: 10,
              backgroundColor: theme.dividerColor,
              valueColor: AlwaysStoppedAnimation(
                plan.isOverdue ? theme.colorScheme.error : AppColors.neon,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _daysLabel(SavingsPlan plan) {
    if (plan.isDueToday) return 'Due today';
    if (plan.isOverdue) {
      final late = -plan.daysRemaining;
      return late == 1 ? '1 day overdue' : '$late days overdue';
    }
    return plan.daysRemaining == 1
        ? '1 day remaining'
        : '${plan.daysRemaining} days remaining';
  }
}

class PlanTargets extends StatelessWidget {
  const PlanTargets({super.key, required this.plan});

  final SavingsPlan plan;

  @override
  Widget build(BuildContext context) {
    final daily = plan.dailyTargetMinor;
    final weekly = plan.weeklyTargetMinor;

    // Nothing honest to put in the two cards once the date has gone, so the
    // screen says what is true instead of showing a target of zero.
    if (daily == null || weekly == null) {
      return _Note(
        text: plan.isDueToday
            ? 'The target date is today.'
            : 'The target date has passed. Set a new one to get a fresh '
                  'daily figure.',
      );
    }

    // IntrinsicHeight, so the two cards match even when one label wraps to
    // two lines. A stretched Row on its own forces an infinite height inside
    // a ListView.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _TargetCard(
              title: 'DAILY TARGET',
              value: '${Money.format(daily)} PKR',
              icon: Icons.calendar_today_rounded,
              accent: AppColors.neon,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _TargetCard(
              title: 'WEEKLY GOAL',
              value: '${Money.format(weekly)} PKR',
              icon: Icons.checklist_rounded,
              accent: Colors.orangeAccent,
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: theme.dividerColor),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.05),
                  blurRadius: 20,
                  spreadRadius: -5,
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 28),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

/// What the assistant suggested, as the paragraph it actually is.
class PlanAdvice extends StatelessWidget {
  const PlanAdvice({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.neon.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.neon.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.neon,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'WHERE TO TRIM',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  color: AppColors.neon.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown while the suggestion is still being written, and only then — the
/// old empty state said "AI analyzing details..." for ever.
class PlanAdviceLoading extends StatelessWidget {
  const PlanAdviceLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const _Note(text: 'Working out where you could trim…');
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
