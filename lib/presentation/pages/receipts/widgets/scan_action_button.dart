import 'package:flutter/material.dart';

/// One of the scanner's big lettered buttons.
class ScanActionButton extends StatelessWidget {
  const ScanActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isPrimary = false,
    this.fullWidth = false,
    super.key,
  });

  final String label;
  final IconData icon;

  /// Null while a scan is running, which is what stops a second tap starting
  /// a second one.
  final VoidCallback? onPressed;

  final bool isPrimary;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final button = ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      // ElevatedButton.icon already puts its label in a Flexible, so this is
      // only about what happens when that Flexible runs out: at a large
      // system font these spaced-out capitals are wider than a small phone
      // (CLAUDE.md §11).
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: isPrimary ? scheme.onSurface : Colors.transparent,
        foregroundColor: isPrimary ? scheme.surface : scheme.onSurfaceVariant,
        elevation: isPrimary ? 4 : 0,
        side: isPrimary
            ? BorderSide.none
            : BorderSide(color: Theme.of(context).dividerColor),
      ),
    );

    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}
