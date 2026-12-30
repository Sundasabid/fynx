import 'package:flutter/material.dart';

import '../../../../core/money/money.dart';

/// How much to put in: a slider between two steppers.
class VaultDepositSlider extends StatelessWidget {
  const VaultDepositSlider({
    required this.amountMinor,
    required this.remainingMinor,
    required this.color,
    required this.symbol,
    required this.onChanged,
    super.key,
  });

  final int amountMinor;
  final int remainingMinor;
  final Color color;
  final String symbol;
  final ValueChanged<int> onChanged;

  /// The slider and the steppers move in whole tens of the major unit, which
  /// is what someone transferring into a jar expects.
  static const int stepMinor = 10 * Money.minorUnitsPerMajor;

  /// One step down from [amountMinor], landing on a round figure.
  static int stepDown(int amountMinor, int remainingMinor) {
    var next = (amountMinor ~/ stepMinor) * stepMinor;
    if (next == amountMinor) next -= stepMinor;
    return next.clamp(0, remainingMinor);
  }

  /// One step up from [amountMinor], landing on a round figure.
  static int stepUp(int amountMinor, int remainingMinor) {
    var next = ((amountMinor + stepMinor - 1) ~/ stepMinor) * stepMinor;
    if (next == amountMinor) next += stepMinor;
    return next.clamp(0, remainingMinor);
  }

  @override
  Widget build(BuildContext context) {
    final canGive = remainingMinor > 0;

    return Row(
      children: [
        _Stepper(
          icon: Icons.remove_circle_outline_rounded,
          label: 'Put in less',
          color: color,
          onPressed: amountMinor > 0
              ? () => onChanged(stepDown(amountMinor, remainingMinor))
              : null,
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: color,
              inactiveTrackColor: color.withValues(
                alpha: Theme.of(context).brightness == Brightness.dark
                    ? 0.1
                    : 0.15,
              ),
              thumbColor: Colors.white,
              overlayColor: color.withValues(alpha: 0.1),
              trackHeight: 12,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 16,
                elevation: 4,
                pressedElevation: 10,
              ),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 30),
            ),
            // Slider speaks in doubles, so the major-unit figure is what it
            // is given and what comes back is converted.
            child: Slider(
              value: amountMinor.asMajorDouble,
              min: 0,
              max: canGive ? remainingMinor.asMajorDouble : 100,
              divisions: remainingMinor > stepMinor
                  ? (remainingMinor ~/ stepMinor).clamp(1, 100)
                  : 10,
              // Without this a screen reader reads out "1250.5", which is
              // not how anyone says an amount of money.
              semanticFormatterCallback: (value) =>
                  '$symbol${Money.format(Money.fromMajor(value), showDecimals: false)}',
              onChanged: canGive
                  ? (value) => onChanged(Money.fromMajor(value))
                  : null,
            ),
          ),
        ),
        _Stepper(
          icon: Icons.add_circle_outline_rounded,
          label: 'Put in more',
          color: color,
          onPressed: amountMinor < remainingMinor
              ? () => onChanged(stepUp(amountMinor, remainingMinor))
              : null,
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: enabled ? color.withValues(alpha: 0.1) : Colors.transparent,
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(
            icon,
            color: enabled ? color : Colors.grey.withValues(alpha: 0.3),
            size: 32,
          ),
        ),
      ),
    );
  }
}
