import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// How the transaction was paid for.
class PaymentMethodTabs extends StatelessWidget {
  const PaymentMethodTabs({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;

  /// The methods the voice matcher can return, in the order they are shown.
  static const List<String> options = ['Cash', 'Card', 'Online'];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          ChoiceChip(
            label: Text(option),
            selected: option == value,
            onSelected: (_) => onChanged(option),
            selectedColor: AppColors.neon.withValues(alpha: 0.2),
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: option == value ? AppColors.neon : null,
            ),
          ),
      ],
    );
  }
}

/// Money out or money in.
///
/// A [Wrap] rather than a [Row] of [Expanded]s: at twice the system font size
/// "Expense" and "Income" side by side overflowed a small phone.
class TransactionTypeTabs extends StatelessWidget {
  const TransactionTypeTabs({
    required this.isIncome,
    required this.onChanged,
    super.key,
  });

  final bool isIncome;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Expense'),
          selected: !isIncome,
          onSelected: (_) => onChanged(false),
          selectedColor: AppColors.danger.withValues(alpha: 0.15),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: !isIncome ? AppColors.danger : null,
          ),
        ),
        ChoiceChip(
          label: const Text('Income'),
          selected: isIncome,
          onSelected: (_) => onChanged(true),
          selectedColor: AppColors.neon.withValues(alpha: 0.2),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: isIncome ? AppColors.neon : null,
          ),
        ),
      ],
    );
  }
}
