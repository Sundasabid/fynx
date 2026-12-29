import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Back and forward a month, either side of the month's name.
///
/// One widget for what used to be three near-identical copies — in the spend
/// card, the income card and the spending heatmap — each with the same two
/// faults: a 16-to-30 pixel tap target on the control that decides which
/// month the whole screen is about, and no label for a screen reader
/// (audit M12, CLAUDE.md §11).
class MonthStepper extends StatelessWidget {
  const MonthStepper({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
    this.foreground = Colors.white,
    this.pattern = 'MMM yyyy',
    this.uppercase = true,
    this.fontSize = 10,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  /// Arrow and label colour. These sit on coloured cards as often as on the
  /// surface, so the caller decides rather than the theme.
  final Color foreground;

  /// How the month is written, e.g. 'MMM yyyy' or 'MMMM yyyy'.
  final String pattern;
  final bool uppercase;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final formatted = DateFormat(pattern).format(month);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Arrow(
          icon: Icons.chevron_left_rounded,
          tooltip: 'Previous month',
          colour: foreground,
          onPressed: onPrevious,
        ),
        // scaleDown, not a clamp and not an ellipsis: the label is full size
        // whenever it fits, and shrinks only where nothing else would.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              uppercase ? formatted.toUpperCase() : formatted,
              maxLines: 1,
              style: TextStyle(
                color: foreground,
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
        _Arrow(
          icon: Icons.chevron_right_rounded,
          tooltip: 'Next month',
          colour: foreground,
          onPressed: onNext,
        ),
      ],
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.icon,
    required this.tooltip,
    required this.colour,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color colour;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, color: colour, size: 18),
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      // The hit area, not the glyph. `padded` would be undone by any
      // enclosing visual density, so the floor is set explicitly.
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    );
  }
}
