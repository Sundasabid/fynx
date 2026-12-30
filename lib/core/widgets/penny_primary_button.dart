import 'package:flutter/material.dart';

import '../../config/themes/app_colors.dart';
import '../../config/themes/app_dimens.dart';
import 'penny_pressable.dart';

/// The one primary CTA button for Fynx — rounded, neon-filled, with a
/// soft glow and a tap-scale press state. Every screen should use this
/// instead of re-styling `ElevatedButton` inline.
class PennyPrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool glow;
  final bool isLoading;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool fullWidth;

  const PennyPrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.glow = true,
    this.isLoading = false,
    this.leadingIcon,
    this.trailingIcon,
    this.fullWidth = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final enabled = onPressed != null && !isLoading;

    final button = Container(
      // A minimum, not a fixed height: at a large system font the label is
      // twice as tall, and a fixed 56 clipped it (CLAUDE.md §11).
      constraints: const BoxConstraints(minHeight: 56),
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.neon,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: glow && enabled
            ? (isDark
                  ? AppColors.neonGlow(blur: 22, opacity: 0.35)
                  : AppColors.neonGlow(
                      blur: 18,
                      opacity: 0.22,
                      offset: const Offset(0, 10),
                    ))
            : const [],
      ),
      child: Center(
        child: isLoading
            ? const SizedBox(
                width: AppIconSize.sm,
                height: AppIconSize.sm,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leadingIcon != null) ...[
                    Icon(
                      leadingIcon,
                      size: AppIconSize.sm,
                      color: Colors.white,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  // Flexible, so a long label at a large font wraps instead
                  // of overflowing the button by a hundred pixels.
                  Flexible(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Icon(
                      trailingIcon,
                      size: AppIconSize.sm,
                      color: Colors.white,
                    ),
                  ],
                ],
              ),
      ),
    );

    return PennyPressable(onTap: enabled ? onPressed : null, child: button);
  }
}
