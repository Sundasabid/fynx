import 'package:flutter/material.dart';

import '../../../../config/themes/app_dimens.dart';

/// The button that creates the vault.
///
/// It was a [GestureDetector] around a fixed-height box: no button trait for a
/// screen reader, no touch feedback, no way to stop a second tap — and every
/// tap minted a fresh UUID, so two taps made two vaults (audit H31).
class ConstructVaultButton extends StatelessWidget {
  const ConstructVaultButton({
    required this.color,
    required this.onPressed,
    required this.saving,
    super.key,
  });

  /// The chosen vault colour, which this button is outlined and lit in.
  final Color color;
  final VoidCallback onPressed;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      enabled: !saving,
      label: saving ? 'Creating your vault' : 'Construct vault',
      excludeSemantics: true,
      child: Material(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: saving ? null : onPressed,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color),
              boxShadow: saving
                  ? const []
                  : [
                      BoxShadow(
                        color: color.withValues(alpha: 0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            child: Container(
              // A minimum rather than a fixed 64, so the label still fits at
              // a large system font (CLAUDE.md §11).
              constraints: const BoxConstraints(minHeight: 64),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.md,
              ),
              child: saving
                  ? SizedBox(
                      width: AppIconSize.sm,
                      height: AppIconSize.sm,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  : Text(
                      'CONSTRUCT VAULT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
