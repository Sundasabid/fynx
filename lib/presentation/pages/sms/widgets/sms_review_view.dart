import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/forms/category_picker.dart';
import '../../../../core/widgets/forms/transaction_date_field.dart';
import '../../../widgets/account_currency.dart';

/// What the parser read, for the user to correct before it is saved.
class SmsReviewView extends StatelessWidget {
  const SmsReviewView({
    required this.merchantController,
    required this.amountController,
    required this.categoryNames,
    required this.categoryStatus,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.isIncome,
    required this.onIsIncomeChanged,
    required this.date,
    required this.onDateChanged,
    required this.onBack,
    required this.onConfirm,
    this.categoryError,
    this.onCategoryRetry,
    super.key,
  });

  final TextEditingController merchantController;
  final TextEditingController amountController;

  final List<String> categoryNames;
  final CategoryPickerStatus categoryStatus;
  final String? selectedCategory;
  final ValueChanged<String> onCategoryChanged;
  final String? categoryError;
  final VoidCallback? onCategoryRetry;

  final bool isIncome;
  final ValueChanged<bool> onIsIncomeChanged;

  final DateTime date;
  final ValueChanged<DateTime> onDateChanged;

  final VoidCallback onBack;
  final VoidCallback onConfirm;

  Future<void> _pickDate(BuildContext context) async {
    final picked = await pickTransactionDate(
      context,
      initial: date,
      // A bank message is about something that has happened.
      lastDate: DateTime.now(),
    );
    if (picked != null) onDateChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Confirm details', style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        TextField(
          controller: merchantController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Merchant / Payee',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          // The field is seeded with a decimal amount, so the point has to be
          // typeable back in once it is deleted.
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          decoration: InputDecoration(
            labelText: 'Amount',
            prefixText: '${context.currencySymbol} ',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        CategoryPicker(
          names: categoryNames,
          status: categoryStatus,
          selected: selectedCategory,
          onChanged: onCategoryChanged,
          errorMessage: categoryError,
          onRetry: onCategoryRetry,
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Is this income (a credit)?'),
          value: isIncome,
          onChanged: onIsIncomeChanged,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Date'),
          subtitle: Text(transactionDateLabel(date)),
          trailing: const Icon(Icons.calendar_today),
          onTap: () => _pickDate(context),
        ),
        const SizedBox(height: 20),
        // A Wrap, not a Row: at a large system font two buttons side by side
        // are wider than a small phone (CLAUDE.md §11).
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 140,
              height: 48,
              child: OutlinedButton(
                onPressed: onBack,
                child: const Text('Back', overflow: TextOverflow.ellipsis),
              ),
            ),
            SizedBox(
              width: 180,
              height: 48,
              child: ElevatedButton(
                onPressed: onConfirm,
                child: const Text(
                  'Confirm & Save',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
