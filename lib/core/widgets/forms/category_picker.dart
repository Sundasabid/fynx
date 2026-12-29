import 'package:flutter/material.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import 'form_fields.dart';

/// What the caller's category read is doing, without this widget having to
/// know which bloc it came from: `core` does not import `presentation`.
enum CategoryPickerStatus { loading, ready, failed }

/// Picks one of the user's own categories.
///
/// Knows the three things the list can be, which the two add-transaction
/// forms did not: an empty list used to render a spinner that never stopped,
/// whether the read was in flight, had come back with nothing, or had
/// failed outright (CLAUDE.md §3).
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.names,
    required this.status,
    required this.selected,
    required this.onChanged,
    this.errorMessage,
    this.onRetry,
    this.icon = Icons.shopping_cart_rounded,
  });

  /// The user's own category names, in the order they should be offered.
  final List<String> names;
  final CategoryPickerStatus status;

  /// The chosen category's name, or null if none has been chosen yet.
  final String? selected;
  final ValueChanged<String> onChanged;

  /// Already friendly: `Failure.userMessage`, never exception text.
  final String? errorMessage;
  final VoidCallback? onRetry;

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (names.isEmpty) {
      switch (status) {
        case CategoryPickerStatus.loading:
          return const _PickerMessage('Loading your categories…');
        case CategoryPickerStatus.failed:
          return _PickerMessage(
            errorMessage ?? 'Your categories could not be loaded.',
            onRetry: onRetry,
          );
        case CategoryPickerStatus.ready:
          return const _PickerMessage(
            'Add a category first — a transaction is filed under one.',
          );
      }
    }

    // A category that has since been deleted leaves the field empty rather
    // than throwing: DropdownButton asserts on a value that is not among
    // its items.
    final value = selected != null && names.contains(selected)
        ? selected
        : null;

    return InputDecorator(
      decoration: fynxFieldDecoration(theme, icon: icon),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          hint: const Text('Select a category'),
          isExpanded: true,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: theme.textTheme.bodySmall?.color,
          ),
          onChanged: (chosen) {
            if (chosen != null) onChanged(chosen);
          },
          items: [
            for (final name in names)
              DropdownMenuItem(
                value: name,
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PickerMessage extends StatelessWidget {
  const _PickerMessage(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: theme.textTheme.bodySmall),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: AppColors.neon,
                minimumSize: const Size(48, 48),
              ),
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}
