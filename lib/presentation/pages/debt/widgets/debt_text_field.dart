import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../config/themes/app_colors.dart';

/// The filled, rounded field this form uses throughout.
class DebtTextField extends StatelessWidget {
  const DebtTextField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.onChanged,
    this.textCapitalization = TextCapitalization.words,
    super.key,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final faint = (isDark ? Colors.white : Colors.black).withValues(
      alpha: 0.05,
    );
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: BorderSide(color: color),
    );

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      onChanged: onChanged,
      // A refusal is shown as the person fixes it, not only on submit.
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: validator,
      style: TextStyle(color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        // A label, not just a hint: a hint disappears the moment there is
        // text, leaving an unlabelled box for a screen reader to read out.
        labelText: hint,
        prefixIcon: Icon(icon, color: AppColors.neon),
        filled: true,
        fillColor: faint,
        border: border(Colors.transparent),
        enabledBorder: border(faint),
        focusedBorder: border(AppColors.neon.withValues(alpha: 0.3)),
      ),
    );
  }
}
