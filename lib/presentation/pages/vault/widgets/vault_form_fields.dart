import 'package:flutter/material.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/validators.dart';

/// A small all-caps caption over one field of the new-vault form.
class VaultFieldLabel extends StatelessWidget {
  const VaultFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Text(
      text,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.4),
      ),
    );
  }
}

/// The large figure at the top of the new-vault screen.
///
/// Full width rather than [IntrinsicWidth]: at a 2x system font the old field
/// grew as wide as its content and took the row with it, and a figure that
/// scrolls inside its own box beats a screen in yellow stripes (audit M12).
/// It is a [TextFormField] now, so "how much?" is answered under the field
/// instead of by one toast that covered three different mistakes.
class VaultGoalAmountField extends StatelessWidget {
  const VaultGoalAmountField({
    required this.controller,
    required this.color,
    super.key,
  });

  final TextEditingController controller;

  /// The chosen vault colour, which the figure is written in.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.center,
      textInputAction: TextInputAction.next,
      validator: (value) => Validators.amount(value, label: 'A goal'),
      style: TextStyle(
        fontSize: 56,
        fontWeight: FontWeight.w900,
        color: color,
        letterSpacing: -2,
      ),
      decoration: InputDecoration(
        hintText: '0.00',
        hintStyle: TextStyle(color: color.withValues(alpha: 0.3)),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        filled: false,
        errorStyle: const TextStyle(fontSize: 12),
        errorMaxLines: 2,
      ),
    );
  }
}

/// What the vault is for: "Japan Trip", "New Car".
class VaultNameField extends StatelessWidget {
  const VaultNameField({required this.controller, super.key});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TextFormField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      // The same ceiling the validator enforces, so the field cannot hold a
      // name the form will refuse.
      maxLength: 60,
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 18,
        color: isDark ? Colors.white : Colors.black,
      ),
      validator: (value) => Validators.name(value, label: 'A vault name'),
      decoration: const InputDecoration(
        hintText: 'e.g., Japan Trip, New Car',
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        filled: false,
        // The 0/60 counter under a field this plain is noise; the ceiling is
        // there to stop a 500-character name, not to be watched.
        counterText: '',
        contentPadding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
      ),
    );
  }
}
