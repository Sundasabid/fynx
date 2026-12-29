import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// Pulls in the part of the conversation above what is on screen.
class LoadOlderButton extends StatelessWidget {
  const LoadOlderButton({
    super.key,
    required this.isLoading,
    required this.onPressed,
  });

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: isLoading
            ? SizedBox(
                width: 22,
                height: 22,
                child: Semantics(
                  label: 'Loading earlier messages',
                  liveRegion: true,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.neon,
                  ),
                ),
              )
            : TextButton(
                onPressed: onPressed,
                child: const Text('Load earlier messages'),
              ),
      ),
    );
  }
}
