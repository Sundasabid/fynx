import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// The filter box over the currency list.
///
/// It carries no [BackdropFilter] any more: the field is a filled box inside
/// the scroll view, so nothing ever passes behind it to blur, and the blur
/// was re-read on every keystroke for no visible difference (audit H30,
/// CLAUDE.md §1).
class CurrencySearchField extends StatelessWidget {
  const CurrencySearchField({
    required this.controller,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final faint = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.black.withValues(alpha: 0.05);

    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(color: color),
    );

    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      decoration: InputDecoration(
        hintText: 'Search currencies...',
        hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.black38),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.neon,
          size: AppIconSize.sm,
        ),
        // A way back to the full list that does not need the keyboard's
        // backspace held down thirty times.
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, child) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded, size: AppIconSize.sm),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : Colors.black.withValues(alpha: 0.03),
        contentPadding: const EdgeInsets.symmetric(vertical: 0),
        border: border(Colors.transparent),
        enabledBorder: border(faint),
        focusedBorder: border(AppColors.neon.withValues(alpha: 0.5)),
      ),
    );
  }
}
