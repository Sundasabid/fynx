import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The logo, the wordmark and a one-line tagline, at the head of an auth
/// screen.
///
/// Login and Sign Up differed only in the tagline, so that is the only
/// parameter.
class AuthMasthead extends StatelessWidget {
  const AuthMasthead({required this.tagline, super.key});

  final String tagline;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        // logo.png already has its own rounded-square card, texture and
        // shadow baked in, so it is shown directly with just an external
        // ambient glow rather than wrapped in a second decorative box.
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: AppColors.neon.withValues(alpha: 0.2),
                blurRadius: 30,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Image.asset(
            'assets/images/logo.png',
            width: 100,
            height: 100,
            fit: BoxFit.contain,
            // The wordmark below says the name, so a missing asset leaves the
            // screen readable; it does not need an error of its own.
            errorBuilder: (context, error, stackTrace) => const SizedBox(
              width: 100,
              height: 100,
              child: Icon(
                Icons.account_balance_wallet_rounded,
                color: AppColors.neon,
                size: 48,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'FYNX',
          style: textTheme.headlineLarge?.copyWith(
            color: AppColors.neon,
            letterSpacing: 4,
            fontSize: 42,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tagline,
          textAlign: TextAlign.center,
          style: textTheme.bodyLarge?.copyWith(
            color: AppColors.textOnDarkMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
