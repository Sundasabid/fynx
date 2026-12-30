import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// A labelled text field in the profile screen's style.
///
/// Five copies of this label-above-a-bordered-box pair were written out in
/// `edit_profile_page.dart` (audit M9).
class GlassInputField extends StatelessWidget {
  const GlassInputField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.hint,
    this.maxLines = 1,
    this.keyboardType = TextInputType.text,
    this.isPassword = false,
    this.validator,
    this.textInputAction,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? hint;
  final int maxLines;
  final TextInputType keyboardType;
  final bool isPassword;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final void Function(String)? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = isDark ? Colors.white : Colors.black;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDark
                  ? AppColors.textOnDarkMuted
                  : AppColors.textOnLightMuted,
              letterSpacing: 0.5,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: ink.withValues(alpha: isDark ? 0.03 : 0.02),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ink.withValues(alpha: 0.08)),
          ),
          child: TextFormField(
            controller: controller,
            maxLines: isPassword ? 1 : maxLines,
            keyboardType: keyboardType,
            obscureText: isPassword,
            validator: validator,
            textInputAction: textInputAction,
            onFieldSubmitted: onFieldSubmitted,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                color: ink.withValues(alpha: 0.3),
                fontWeight: FontWeight.w500,
              ),
              prefixIcon: Icon(icon, color: AppColors.neon, size: 22),
              border: InputBorder.none,
              // The box draws its own border, so the error text has to sit
              // outside it or it is clipped by the rounded corner.
              errorStyle: TextStyle(color: theme.colorScheme.error),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
