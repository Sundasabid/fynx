import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../../widgets/account_currency.dart';

/// The large amount at the top of the Radar form.
///
/// Full width rather than [IntrinsicWidth]: a validation message under a
/// field squeezed to the width of "0.00" wraps to four lines.
class SubscriptionAmountField extends StatelessWidget {
  const SubscriptionAmountField({required this.controller, super.key});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final faint = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.4);

    return Column(
      children: [
        Text(
          'AMOUNT',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
            color: faint,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          // A decimal keypad still offers other characters on some keyboards,
          // and a pasted value can hold anything at all.
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          textAlign: TextAlign.center,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) => Validators.amount(value, label: 'An amount'),
          style: const TextStyle(
            fontSize: 56,
            fontWeight: FontWeight.w900,
            color: AppColors.neon,
            letterSpacing: -2,
          ),
          decoration: InputDecoration(
            hintText: '0.00',
            hintStyle: TextStyle(color: AppColors.neon.withValues(alpha: 0.3)),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            filled: false,
            prefixText: '${context.currencySymbol} ',
            prefixStyle: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: AppColors.neon.withValues(alpha: 0.5),
            ),
            errorStyle: const TextStyle(fontSize: 12),
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }
}
