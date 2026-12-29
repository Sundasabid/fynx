import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// A dot and two words saying whether anything needs attention.
///
/// Lifted out of [InsightsPage], which was 569 lines (audit M9).
class SpendingPulse extends StatelessWidget {
  const SpendingPulse({super.key, required this.needsAttention});

  /// True when at least one insight is high priority.
  final bool needsAttention;

  @override
  Widget build(BuildContext context) {
    final color = needsAttention ? AppColors.danger : AppColors.neon;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PulseDot(color: color),
        const SizedBox(width: AppSpacing.sm),
        // Flexible so the words wrap rather than push the Clear Alerts button
        // off the right of the row at a large font (audit M12).
        Flexible(
          child: Text(
            needsAttention ? 'ACTION REQUIRED' : 'SPENDING STABLE',
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(
                  alpha: 0.5 * (1 - _controller.value),
                ),
                blurRadius: 10 * _controller.value,
                spreadRadius: 4 * _controller.value,
              ),
            ],
          ),
        );
      },
    );
  }
}
