import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// How sure the extraction was, and what that asks of the person.
///
/// Says it in words as well as colour: a badge that means "check this" only
/// by being amber tells a colour-blind person nothing (CLAUDE.md §11).
class ConfidenceBadge extends StatelessWidget {
  const ConfidenceBadge({required this.confidence, super.key});

  final double confidence;

  /// At or above this, the extraction is taken as read.
  static const double high = 0.8;

  /// Below this, the person is asked to verify rather than check.
  static const double medium = 0.5;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (confidence) {
      >= high => (AppColors.neon, 'High confidence'),
      >= medium => (AppColors.warning, 'Medium confidence — please check'),
      _ => (AppColors.danger, 'Low confidence — please verify'),
    };

    return Chip(
      label: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
      backgroundColor: color.withValues(alpha: 0.12),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
    );
  }
}
