import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../config/themes/app_colors.dart';

/// The first thing Flutter renders, shown while auth state is still
/// resolving (and for a guaranteed minimum time on cold start — see
/// `AppView` in main.dart). Pure code + the app's own icon mark, no
/// illustration images — those didn't scale cleanly across screen sizes.
///
/// Same visuals regardless of system light/dark mode — this is branding,
/// not a themed surface.
class AppSplashScreen extends StatefulWidget {
  const AppSplashScreen({super.key});

  @override
  State<AppSplashScreen> createState() => _AppSplashScreenState();
}

class _AppSplashScreenState extends State<AppSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // logo.png already has its own rounded-square card, texture,
            // and shadow baked in, so it's shown directly with just an
            // external ambient glow rather than wrapped in a second box.
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final glow = 0.25 + (0.15 * _pulseController.value);
                return Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: AppColors.neonGlow(blur: 36, opacity: glow),
                  ),
                  child: child,
                );
              },
              child: Image.asset(
                'assets/images/logo.png',
                width: 96,
                height: 96,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'FYNX',
              style: GoogleFonts.poppins(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: 4,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.neon.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
