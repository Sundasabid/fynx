import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// The Co-Pilot's own title block.
class CopilotHeader extends StatelessWidget {
  const CopilotHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.rocket_launch_rounded,
          color: AppColors.neon,
          size: AppIconSize.lg,
        ),
        const SizedBox(width: 12),
        // Expanded, because at twice the system font size "Your AI financial
        // advisor" beside the rocket is wider than a phone (CLAUDE.md §11).
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Co-Pilot',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              Text(
                'Your AI financial advisor',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
