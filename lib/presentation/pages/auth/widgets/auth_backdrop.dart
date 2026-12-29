import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The dark, faintly-ruled background every auth screen sits on.
///
/// Login and Sign Up each carried their own private copy of the painter below
/// — the same forty lines, twice — and each rebuilt the same
/// `Scaffold > Stack > SafeArea > SingleChildScrollView` frame around it. The
/// frame matters as much as the pattern: without the scroll view these forms
/// are taller than a small phone once the keyboard is up, and without the
/// `SafeArea` the logo sits under the notch.
class AuthBackdrop extends StatelessWidget {
  const AuthBackdrop({
    required this.child,
    this.centerVertically = false,
    super.key,
  });

  final Widget child;

  /// Whether a short [child] sits in the middle of the screen rather than at
  /// the top. It still scrolls once it is taller than the viewport, which a
  /// plain `Center` would not: these screens have to survive a large system
  /// font and an open keyboard (CLAUDE.md §11).
  final bool centerVertically;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _PolyBackgroundPainter()),
            ),
          ),
          SafeArea(
            child: centerVertically
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: child,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: child,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Diagonal hairlines with a soft green bloom at the top.
///
/// Behind a [RepaintBoundary] because the form in front of it repaints on
/// every keystroke, and this pattern never changes — without the boundary the
/// whole backdrop is rasterised again each time a character is typed.
class _PolyBackgroundPainter extends CustomPainter {
  const _PolyBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final path = Path();
    for (var i = 0; i < size.width; i += 40) {
      path.moveTo(i.toDouble(), 0);
      path.lineTo(size.width, size.height - i);
      path.moveTo(0, i.toDouble());
      path.lineTo(size.width - i, size.height);
    }
    canvas.drawPath(path, paint);

    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final gradient = RadialGradient(
      center: const Alignment(0, -0.5),
      radius: 1.2,
      colors: [AppColors.neon.withValues(alpha: 0.05), Colors.transparent],
    );
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
