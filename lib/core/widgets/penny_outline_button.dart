import 'package:flutter/material.dart';

import '../../config/themes/app_colors.dart';
import '../../config/themes/app_dimens.dart';
import 'penny_pressable.dart';

/// Secondary CTA — outlined, transparent fill, same radius/height as
/// [PennyPrimaryButton] so the two sit flush in a button row.
class PennyOutlineButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Widget? leading;
  final bool fullWidth;

  const PennyOutlineButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.leading,
    this.fullWidth = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final button = Container(
      height: 56,
      width: fullWidth ? double.infinity : null,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: border, width: 1),
        color: Colors.transparent,
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppSpacing.md),
          ],
          Text(
            text,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );

    return PennyPressable(onTap: onPressed, child: button);
  }
}

/// Low-emphasis "ghost" action — no border, no fill, text-only. Use for
/// tertiary actions (e.g. "Skip", "Not now") that shouldn't compete with
/// a primary/outline pair.
class PennyGhostButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Widget? leading;

  const PennyGhostButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final button = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppSpacing.sm),
          ],
          Text(
            text,
            style: theme.textTheme.labelLarge?.copyWith(
              color: AppColors.neon,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return PennyPressable(onTap: onPressed, pressedScale: 0.96, child: button);
  }
}
