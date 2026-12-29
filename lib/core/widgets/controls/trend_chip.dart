import 'package:flutter/material.dart';

/// How a month compares with the one before it: an arrow and a percentage.
///
/// One widget for what used to be two copies, in the spend card and the
/// income card. Both showed the direction with an arrow and a colour and
/// said nothing to a screen reader (CLAUDE.md §11).
class TrendChip extends StatelessWidget {
  const TrendChip({
    super.key,
    required this.percentChange,
    this.foreground = Colors.white,
  });

  final double percentChange;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final isUp = percentChange >= 0;
    final amount = percentChange.abs().toStringAsFixed(1);
    final direction = isUp ? 'more' : 'less';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: foreground.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUp ? Icons.trending_up : Icons.trending_down,
            color: foreground,
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            '$amount%',
            semanticsLabel: '$amount percent $direction than last month',
            style: TextStyle(
              color: foreground,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
