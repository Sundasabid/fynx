import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/widgets/forms/category_picker.dart';
import '../../../../core/widgets/forms/transaction_date_field.dart';
import 'scan_action_button.dart';
import 'scan_category_chips.dart';
import '../../../widgets/account_currency.dart';

/// The fields the server read, for the user to correct before they are saved.
///
/// Every value is editable: the reading is a suggestion, not a verdict. The
/// controllers belong to the page, which seeds them once the scan lands and
/// disposes them.
class ScanReviewForm extends StatelessWidget {
  const ScanReviewForm({
    required this.localImagePath,
    required this.merchantController,
    required this.amountController,
    required this.categoryNames,
    required this.categoryStatus,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.date,
    required this.onDateChanged,
    required this.onConfirm,
    required this.onRescan,
    this.categoryError,
    this.onCategoryRetry,
    super.key,
  });

  /// The photo as it sits on this phone. The stored copy would be a round trip
  /// for a picture that was on screen a moment ago.
  final String? localImagePath;

  final TextEditingController merchantController;
  final TextEditingController amountController;

  final List<String> categoryNames;
  final CategoryPickerStatus categoryStatus;
  final String? selectedCategory;
  final ValueChanged<String> onCategoryChanged;
  final String? categoryError;
  final VoidCallback? onCategoryRetry;

  final DateTime date;
  final ValueChanged<DateTime> onDateChanged;

  final VoidCallback onConfirm;
  final VoidCallback? onRescan;

  Future<void> _pickDate(BuildContext context) async {
    final picked = await pickTransactionDate(
      context,
      initial: date,
      // A receipt cannot be for a purchase that has not happened yet.
      lastDate: DateTime.now(),
    );
    if (picked != null) onDateChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final path = localImagePath;

    return SingleChildScrollView(
      key: const ValueKey('review'),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (path != null) _OriginalScan(path: path),
          const SizedBox(height: 32),
          const _FieldLabel('MERCHANT'),
          _ScanTextField(
            controller: merchantController,
            hint: 'Where did you spend?',
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 24),
          _FieldLabel('AMOUNT (${context.currencyCode})'),
          _ScanTextField(
            controller: amountController,
            hint: '0.00',
            // The field is seeded with a decimal amount, so the keyboard has
            // to offer a decimal point and the formatter has to allow one
            // back in. Digits only, as it was, meant deleting the point left
            // no way to type it again — and the remaining digits then read as
            // a hundred times the amount.
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: AppColors.neon,
            ),
          ),
          const SizedBox(height: 24),
          const _FieldLabel('CATEGORY'),
          ScanCategoryChips(
            names: categoryNames,
            status: categoryStatus,
            selected: selectedCategory,
            onChanged: onCategoryChanged,
            errorMessage: categoryError,
            onRetry: onCategoryRetry,
          ),
          const SizedBox(height: 24),
          const _FieldLabel('DATE'),
          Semantics(
            button: true,
            label: 'Receipt date, ${transactionDateLabel(date)}',
            child: InkWell(
              onTap: () => _pickDate(context),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_month_rounded, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        transactionDateLabel(date),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 48),
          ScanActionButton(
            label: 'CONFIRM & LOG',
            icon: Icons.check_circle_rounded,
            onPressed: onConfirm,
            isPrimary: true,
            fullWidth: true,
          ),
          const SizedBox(height: 12),
          ScanActionButton(
            label: 'RE-SCAN',
            icon: Icons.refresh_rounded,
            onPressed: onRescan,
            fullWidth: true,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: 12,
          letterSpacing: 1,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

class _ScanTextField extends StatelessWidget {
  const _ScanTextField({
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.style,
  });

  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      style: style ?? const TextStyle(fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
      ),
    );
  }
}

/// The photo, captioned, at the head of the review.
class _OriginalScan extends StatelessWidget {
  const _OriginalScan({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 200,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(
              File(path),
              fit: BoxFit.cover,
              // Decoded to the strip's own height rather than the camera's
              // full resolution: a phone photo is several megabytes decoded,
              // and this shows it 200 logical pixels tall (CLAUDE.md §1).
              cacheHeight: 400,
              semanticLabel: 'The receipt photo you just took',
              errorBuilder: (context, error, stackTrace) => ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: const Center(
                  child: Icon(Icons.broken_image_rounded, size: 40),
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black54],
                ),
              ),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'ORIGINAL SCAN',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
