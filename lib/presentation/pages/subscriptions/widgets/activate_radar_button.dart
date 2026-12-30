import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// Saves the subscription.
///
/// Holds and spins while the save is in flight, so a second tap cannot make
/// a second subscription with a second id the server cannot tell apart
/// (CLAUDE.md §9, audit H22).
class ActivateRadarButton extends StatelessWidget {
  const ActivateRadarButton({
    required this.onPressed,
    required this.saving,
    super.key,
  });

  final VoidCallback onPressed;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: !saving,
      label: saving ? 'Saving' : 'Activate radar',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.neon,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.neon.withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: saving ? null : onPressed,
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              width: double.infinity,
              height: 64,
              child: Center(
                child: saving
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const _Label(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.radar_rounded, color: Colors.white),
        SizedBox(width: 8),
        Flexible(
          child: Text(
            'ACTIVATE RADAR',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
