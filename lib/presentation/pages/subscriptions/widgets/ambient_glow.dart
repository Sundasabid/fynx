import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The two soft colour washes behind the Radar forms.
///
/// Its own widget, and `const`, so the blur is not rebuilt every time a
/// letter is typed into the form in front of it: a full-screen
/// [BackdropFilter] is one of the most expensive things a phone can be asked
/// to draw (CLAUDE.md §1).
class AmbientGlow extends StatelessWidget {
  const AmbientGlow({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          children: [
            Positioned(
              top: -50,
              left: -50,
              child: _Orb(color: AppColors.neon.withValues(alpha: 0.15)),
            ),
            Positioned(
              bottom: -100,
              right: -50,
              child: _Orb(
                size: 300,
                color: Colors.purpleAccent.withValues(alpha: 0.1),
              ),
            ),
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
              child: const ColoredBox(color: Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.color, this.size = 200});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }
}
