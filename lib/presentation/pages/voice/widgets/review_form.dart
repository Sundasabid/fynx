import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/utils/validators.dart';
import '../../../../domain/entities/category.dart';
import '../../../widgets/account_currency.dart';
import 'confidence_badge.dart';
import 'review_choice_tabs.dart';
import 'review_date_field.dart';
import 'review_field_label.dart';

/// Everything the person checks before a spoken transaction is written.
class ReviewForm extends StatelessWidget {
  const ReviewForm({
    required this.confidence,
    required this.transcript,
    required this.amountController,
    required this.merchantController,
    required this.categories,
    required this.category,
    required this.onCategoryChanged,
    required this.paymentMethod,
    required this.onPaymentMethodChanged,
    required this.isIncome,
    required this.onTypeChanged,
    required this.date,
    required this.onDateChanged,
    required this.saving,
    required this.onSave,
    super.key,
  });

  final double confidence;
  final String transcript;
  final TextEditingController amountController;
  final TextEditingController merchantController;
  final List<CategoryEntity> categories;
  final String? category;
  final ValueChanged<String?> onCategoryChanged;
  final String paymentMethod;
  final ValueChanged<String> onPaymentMethodChanged;
  final bool isIncome;
  final ValueChanged<bool> onTypeChanged;
  final DateTime date;
  final ValueChanged<DateTime> onDateChanged;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ConfidenceBadge(confidence: confidence),
        const SizedBox(height: 16),
        _TranscriptCard(transcript: transcript),
        const SizedBox(height: 20),

        const ReviewFieldLabel('Amount *'),
        const SizedBox(height: 8),
        TextFormField(
          controller: amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) => Validators.amount(value, label: 'An amount'),
          decoration: InputDecoration(
            hintText: 'Required',
            prefixText: '${context.currencySymbol} ',
          ),
        ),
        const SizedBox(height: 16),

        const ReviewFieldLabel('Who you paid / received from'),
        const SizedBox(height: 8),
        TextFormField(
          controller: merchantController,
          textCapitalization: TextCapitalization.words,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) => Validators.name(value, label: 'A name'),
        ),
        const SizedBox(height: 16),

        const ReviewFieldLabel('Category'),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: categories.any((entry) => entry.name == category)
              ? category
              : null,
          hint: const Text('Select a category'),
          items: [
            for (final entry in categories)
              DropdownMenuItem(value: entry.name, child: Text(entry.name)),
          ],
          onChanged: onCategoryChanged,
        ),
        const SizedBox(height: 16),

        const ReviewFieldLabel('Payment method'),
        const SizedBox(height: 8),
        PaymentMethodTabs(
          value: paymentMethod,
          onChanged: onPaymentMethodChanged,
        ),
        const SizedBox(height: 16),

        const ReviewFieldLabel('Type'),
        const SizedBox(height: 8),
        TransactionTypeTabs(isIncome: isIncome, onChanged: onTypeChanged),
        const SizedBox(height: 16),

        const ReviewFieldLabel('Date'),
        const SizedBox(height: 8),
        ReviewDateField(date: date, onChanged: onDateChanged),
        const SizedBox(height: 28),

        _SaveButton(saving: saving, onSave: onSave),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// What the app heard, word for word.
class _TranscriptCard extends StatelessWidget {
  const _TranscriptCard({required this.transcript});

  final String transcript;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          '"$transcript"',
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.saving, required this.onSave});

  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: saving ? null : onSave,
        child: saving
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Text(
                'Save Transaction',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}
