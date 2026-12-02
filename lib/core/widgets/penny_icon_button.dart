import 'package:flutter/material.dart';

import '../../config/themes/app_colors.dart';
import '../../config/themes/app_dimens.dart';
import 'penny_pressable.dart';

/// Circular icon button — the one shape used for back buttons, close
/// buttons, and any standalone icon action floating on a card/appbar.
class PennyIconCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;

  const PennyIconCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 44,
    this.iconSize = AppIconSize.sm,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return PennyPressable(
      onTap: onPressed,
      pressedScale: 0.9,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: border, width: 1),
        ),
        child: Icon(icon, size: iconSize),
      ),
    );
  }
}

/// Standard back affordance — one glyph, one size, everywhere. Screens
/// with a custom app bar (i.e. not using `PennyPageScaffold`) should use
/// this instead of hand-rolling `Icons.arrow_back`/`arrow_back_ios_new`
/// at whatever size felt right at the time.
class PennyBackButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const PennyBackButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return PennyIconCircleButton(
      icon: Icons.arrow_back_ios_new_rounded,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}
