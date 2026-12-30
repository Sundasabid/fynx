import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The small caption above a field on the confirm screen.
class ReviewFieldLabel extends StatelessWidget {
  const ReviewFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: isDark ? AppColors.textOnDarkMuted : AppColors.textOnLightMuted,
      ),
    );
  }
}
