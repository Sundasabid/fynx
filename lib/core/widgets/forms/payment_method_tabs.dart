import 'package:flutter/material.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../config/themes/theme_surfaces.dart';

/// A segmented choice of how the money moved.
///
/// The options differ between an expense (Cash, Card, Online) and an income
/// (Cash, Bank, Digital), which is all that differed between the two copies
/// of this sixty-five-line widget, so the caller passes them.
class PaymentMethodTabs extends StatelessWidget {
  const PaymentMethodTabs({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: _Tab(
                label: option,
                selected: option == value,
                onTap: () => onChanged(option),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          // A minimum, not a height: the label has to fit at a large system
          // font, and twelve points of padding around one line does not
          // leave room for two (audit M13).
          constraints: const BoxConstraints(minHeight: 48 - 12),
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.md,
            horizontal: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected ? theme.cardSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected && !isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: selected
                    ? (isDark
                          ? AppColors.neon
                          : theme.textTheme.bodyLarge?.color)
                    : (isDark
                          ? AppColors.textOnDarkMuted
                          : AppColors.textOnLightMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
