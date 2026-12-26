import 'package:flutter/material.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';

/// The three non-data states every async screen owes the user, as one set of
/// widgets instead of twelve hand-rolled copies (audit H8, CLAUDE.md §3).
///
/// Each screen keeps its own layout and decides *when* to show these; what
/// they standardise is what a loader, an empty screen and a failed screen
/// look like, and that a failure always offers a way out. Colours come from
/// the theme, so all three follow light and dark mode without an `isDark`
/// branch in the caller (audit L4).

/// Centres [child], and lets it scroll rather than overflow when the space
/// is too short for it.
///
/// At a system font of 2x on a small phone an icon, a title and two lines of
/// text are taller than what is left under a header, and a Column in a fixed
/// box has no answer for that but the yellow stripes (audit M12/M13).
///
/// A CustomScrollView holding one SliverFillRemaining is the way to say
/// "centre it if it fits, scroll it if it does not" without measuring
/// anything: the sliver is given the viewport height as a minimum and is
/// free to be taller. A LayoutBuilder here would be wrong — a caller that
/// puts this inside its own SliverFillRemaining asks the child for its
/// intrinsic height, and a LayoutBuilder cannot answer that.
///
/// Because this is itself a scroll view, it must not be nested inside
/// another one along the same axis: a caller that already has a
/// CustomScrollView wraps the content in its own SliverFillRemaining rather
/// than putting this inside it.
class _CentredOrScrollable extends StatelessWidget {
  const _CentredOrScrollable({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(hasScrollBody: false, child: Center(child: child)),
      ],
    );
  }
}

/// The first-page loader: a centred spinner, labelled for screen readers.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key, this.label = 'Loading'});

  /// What a screen reader announces while the spinner turns.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        label: label,
        liveRegion: true,
        child: const CircularProgressIndicator(color: AppColors.neon),
      ),
    );
  }
}

/// Nothing to show yet, which is not an error: an icon, a title and a line
/// saying what would put something here.
class AppEmptyView extends StatelessWidget {
  const AppEmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;

  /// An optional button — "Add your first budget" and the like.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color;

    return _CentredOrScrollable(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              // Decorative: the title below already says what this means, so
              // a screen reader would only repeat itself.
              size: AppIconSize.hero,
              color: muted?.withValues(alpha: 0.4),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.xl),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Something failed: the short, already-friendly message from a [Failure],
/// and a Retry button.
///
/// The message is never a stack trace or a server string — callers pass
/// `state.errorMessage`, which comes from `Failure.userMessage` (audit H2,
/// CLAUDE.md never-ignore rule 11). Retry is not optional: a screen that can
/// fail and cannot be reloaded is a dead end.
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'Retry',
  });

  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _CentredOrScrollable(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: AppIconSize.lg,
              color: AppColors.danger,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            // A tap target of its own, at least 48 high (CLAUDE.md §11).
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.neon,
                minimumSize: const Size(96, 48),
              ),
              child: Text(retryLabel),
            ),
          ],
        ),
      ),
    );
  }
}
