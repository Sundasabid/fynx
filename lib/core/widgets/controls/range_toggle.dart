import 'package:flutter/material.dart';

import '../../../config/themes/app_dimens.dart';

/// Switches a total between one month and everything.
///
/// One widget for what used to be two copies, in the spend card and the
/// income card, each a bare GestureDetector: a 22-pixel-high target that a
/// screen reader read as the single word "MONTHLY" — no indication that it
/// was a button, or of what tapping it would do (audit M12, CLAUDE.md §11).
class RangeToggle extends StatelessWidget {
  const RangeToggle({
    super.key,
    required this.isAllTime,
    required this.onTap,
    this.foreground = Colors.white,
  });

  final bool isAllTime;
  final VoidCallback onTap;

  /// Label colour. These sit on coloured cards, so the caller decides.
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isAllTime
          ? 'Showing all time. Switch to this month'
          : 'Showing one month. Switch to all time',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        // The chip is 22 high by design. The transparent padding around it
        // brings the tap area to 48 without changing how it looks.
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: isAllTime ? 0.3 : 0.1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: foreground.withValues(alpha: 0.2)),
            ),
            child: Text(
              isAllTime ? 'ALL TIME' : 'MONTHLY',
              style: TextStyle(
                color: foreground,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
