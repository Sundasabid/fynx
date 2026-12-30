import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../widgets/account_currency.dart';
import 'debt_text_field.dart';

class DebtAmountField extends StatelessWidget {
  const DebtAmountField({required this.controller, super.key});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final faint = (isDark ? Colors.white : Colors.black).withValues(
      alpha: 0.38,
    );

    return Column(
      children: [
        Text(
          'AMOUNT (${context.currencyCode})',
          textAlign: TextAlign.center,
          style: TextStyle(color: faint, fontSize: 12, letterSpacing: 2),
        ),
        TextFormField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          // The decimal keypad still offers other characters on some
          // keyboards, and a pasted value can hold anything at all.
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          textAlign: TextAlign.center,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) => Validators.amount(value, label: 'An amount'),
          style: TextStyle(
            fontSize: 56,
            fontWeight: FontWeight.w900,
            color: isDark ? Colors.white : Colors.black87,
          ),
          decoration: InputDecoration(
            hintText: '0.00',
            hintStyle: TextStyle(
              color: (isDark ? Colors.white : Colors.black).withValues(
                alpha: 0.12,
              ),
            ),
            border: InputBorder.none,
            // Centred, because the field is: left-aligned under a 56-point
            // centred figure reads as belonging to something else.
            errorStyle: const TextStyle(fontSize: 12),
            errorMaxLines: 2,
          ),
          textAlignVertical: TextAlignVertical.center,
        ),
      ],
    );
  }
}

class DebtWhoHeader extends StatelessWidget {
  const DebtWhoHeader({
    required this.isManualMode,
    required this.canChooseContact,
    required this.onToggle,
    super.key,
  });

  final bool isManualMode;
  final bool canChooseContact;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(
          'WHO?',
          style: TextStyle(
            color: (isDark ? Colors.white : Colors.black).withValues(
              alpha: 0.38,
            ),
            fontSize: 12,
            letterSpacing: 2,
          ),
        ),
        // A TextButton, not a GestureDetector around ten-point text: that
        // was a target about fifteen pixels tall, for the control that
        // switches how the whole form works (CLAUDE.md §11).
        //
        // Hidden with contacts refused: switching to a picker that cannot
        // read the address book is a dead end.
        if (canChooseContact)
          TextButton(
            onPressed: onToggle,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Text(
              isManualMode ? 'CHOOSE CONTACT' : 'ADD MANUALLY',
              style: const TextStyle(
                color: AppColors.neon,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
          ),
      ],
    );
  }
}

class DebtManualFields extends StatelessWidget {
  const DebtManualFields({
    required this.nameController,
    required this.phoneController,
    required this.onNameChanged,
    super.key,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final ValueChanged<String> onNameChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DebtTextField(
          controller: nameController,
          hint: 'Person name',
          icon: Icons.person_rounded,
          onChanged: onNameChanged,
          validator: (value) => Validators.name(value, label: 'A name'),
        ),
        const SizedBox(height: 12),
        DebtTextField(
          controller: phoneController,
          hint: 'Phone number (optional)',
          icon: Icons.phone_rounded,
          keyboardType: TextInputType.phone,
          textCapitalization: TextCapitalization.none,
        ),
      ],
    );
  }
}

class DebtPersonError extends StatelessWidget {
  const DebtPersonError({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 12),
      child: Text(
        message,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
        ),
      ),
    );
  }
}

class DebtSaveButton extends StatelessWidget {
  const DebtSaveButton({
    required this.saving,
    required this.onPressed,
    super.key,
  });

  final bool saving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: ElevatedButton(
        onPressed: saving ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.neon,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        ),
        child: saving
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.black,
                ),
              )
            : const Text(
                'SAVE ENTRY',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
      ),
    );
  }
}
