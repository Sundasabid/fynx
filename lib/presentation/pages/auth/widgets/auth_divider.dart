import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// A hairline with a caption in the middle: "Or continue with".
class AuthDivider extends StatelessWidget {
  const AuthDivider({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final hairline = Divider(color: Colors.white.withValues(alpha: 0.1));

    return Row(
      children: [
        Expanded(child: hairline),
        // Flexible, because at a large system font this caption alone is
        // wider than a small phone's card, and the Expanded rules on either
        // side cannot shrink past zero to make room for it (CLAUDE.md §11).
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.textOnDarkMuted),
            ),
          ),
        ),
        Expanded(child: hairline),
      ],
    );
  }
}
