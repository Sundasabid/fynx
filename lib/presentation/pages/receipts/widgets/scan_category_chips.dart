import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/widgets/forms/category_picker.dart';

/// Picks one of the user's own categories, as a row of chips.
///
/// The scanner's picker used to map `state.categories` straight to a `Wrap`.
/// An account whose categories had not arrived yet, or whose read had failed,
/// got an empty `Wrap` — nothing at all on screen where the picker should be,
/// with no way to tell the two apart or to try again (CLAUDE.md §3).
///
/// It shares [CategoryPickerStatus] with the dropdown the add-transaction
/// forms use, so there is one vocabulary for the same three cases.
class ScanCategoryChips extends StatelessWidget {
  const ScanCategoryChips({
    required this.names,
    required this.status,
    required this.selected,
    required this.onChanged,
    this.errorMessage,
    this.onRetry,
    super.key,
  });

  final List<String> names;
  final CategoryPickerStatus status;
  final String? selected;
  final ValueChanged<String> onChanged;

  /// Already friendly: `Failure.userMessage`, never exception text.
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (status == CategoryPickerStatus.loading) {
      return Row(
        children: [
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text('Loading your categories…', style: theme.textTheme.bodySmall),
        ],
      );
    }

    if (status == CategoryPickerStatus.failed) {
      return Row(
        children: [
          Expanded(
            child: Text(
              errorMessage ?? 'Could not load your categories.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      );
    }

    if (names.isEmpty) {
      return Text(
        'You have no categories yet. Add one in Settings.',
        style: theme.textTheme.bodySmall,
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final name in names)
          _CategoryChip(
            name: name,
            isSelected: selected?.toLowerCase() == name.toLowerCase(),
            onTap: () => onChanged(name),
          ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.name,
    required this.isSelected,
    required this.onTap,
  });

  final String name;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // A chip was a GestureDetector around a padded Container: about 38 logical
    // pixels tall, with no spoken role and no way for a screen reader to say
    // which one was chosen (CLAUDE.md §11).
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.neon : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.neon : theme.dividerColor,
            ),
          ),
          child: Text(
            name,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 12,
              color: isSelected
                  ? AppColors.textOnLight
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
