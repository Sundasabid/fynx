import 'package:flutter/material.dart';

import '../../../config/themes/app_colors.dart';

/// The first thing Flutter renders, shown while auth state is still
/// resolving. Shows bg1, then a tap on "Next" crossfades to bg2 — this
/// doesn't depend on the OS's native splash screen, because Android 12+
/// only allows a centered icon on a solid color at that true native level
/// (a hard platform restriction, not something any Flutter package can
/// override), so bg1 could never reliably appear there on modern devices.
/// Showing it here instead guarantees it's actually seen.
///
/// Same visuals regardless of system light/dark mode — this is branding,
/// not a themed surface.
class AppSplashScreen extends StatefulWidget {
  const AppSplashScreen({super.key});

  @override
  State<AppSplashScreen> createState() => _AppSplashScreenState();
}

class _AppSplashScreenState extends State<AppSplashScreen> {
  bool _showSecondImage = false;

  void _advance() {
    if (!_showSecondImage) setState(() => _showSecondImage = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020508),
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: Image.asset(
              _showSecondImage ? 'assets/images/bg2.png' : 'assets/images/bg1.png',
              key: ValueKey(_showSecondImage),
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 64,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _showSecondImage
                    ? SizedBox(
                        key: const ValueKey('loading'),
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.neon.withValues(alpha: 0.8),
                        ),
                      )
                    : _NextButton(key: const ValueKey('next'), onTap: _advance),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NextButton extends StatelessWidget {
  final VoidCallback onTap;
  const _NextButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.neon,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.neon.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Next',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              SizedBox(width: 6),
              Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
