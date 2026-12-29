import 'package:flutter/material.dart';

import '../../../config/themes/app_colors.dart';

/// The look of a field on Fynx's own forms: a filled box with a tinted
/// square holding its icon.
///
/// One decoration for what was the same forty-four lines in Add Expense and
/// Add Income, byte for byte (CLAUDE.md DRY).
InputDecoration fynxFieldDecoration(ThemeData theme, {required IconData icon}) {
  final isDark = theme.brightness == Brightness.dark;

  return InputDecoration(
    filled: true,
    fillColor: isDark ? AppColors.darkSurface : theme.colorScheme.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    prefixIcon: Container(
      margin: const EdgeInsets.only(left: 12, right: 10),
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.neon.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: AppColors.neon, size: 20),
    ),
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: theme.dividerColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: AppColors.neon.withValues(alpha: 0.5),
        width: 1.5,
      ),
    ),
  );
}

/// The caption above one of those fields.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: isDark ? AppColors.textOnDarkMuted : AppColors.textOnLightMuted,
      ),
    );
  }
}
