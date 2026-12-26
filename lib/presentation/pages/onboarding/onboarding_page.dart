import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/widgets/penny_primary_button.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

/// A single welcome screen — replaces the previous multi-slide, image-based
/// carousel (the old `onboarding_sms.png`/`onboarding_ai_v2.png` slides
/// didn't scale cleanly across screen sizes). The hero is `logo.png` — the
/// finished, already-polished icon-card graphic (rounded square, texture,
/// shadow all baked in) — everything else is layout code and Material
/// icons, using the same theme tokens as the rest of the app so it
/// respects light/dark mode properly, which the old hardcoded-white
/// version never did.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  late final Animation<double> _heroScale;
  late final Animation<double> _fade;

  static const _highlights = [
    (
      icon: Icons.receipt_long_rounded,
      title: 'Automatic expense tracking',
      description:
          'Scan receipts or paste a bank SMS — Fynx categorizes it for you.',
    ),
    (
      icon: Icons.auto_awesome_rounded,
      title: 'AI financial co-pilot',
      description:
          'Ask Fynx anything about your spending, budgets, or savings goals.',
    ),
    (
      icon: Icons.lock_rounded,
      title: 'Private by design',
      description:
          'Your financial data stays yours — nothing is shared without your say.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _heroScale = Tween(
      begin: 0.85,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack));
    _fade = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0, 0.6, curve: Curves.easeOut),
    );
    _entrance.forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _getStarted(BuildContext context) async {
    final settingsService = context.read<SettingsService>();
    await settingsService.setHasSeenOnboarding(true);
    if (context.mounted) {
      context.go(Routes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
          child: Column(
            children: [
              const Spacer(flex: 3),
              FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _heroScale,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.lg + 4),
                      boxShadow: AppColors.neonGlow(
                        blur: 48,
                        spread: 4,
                        opacity: isDark ? 0.35 : 0.22,
                      ),
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 168,
                      height: 168,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxxl),
              FadeTransition(
                opacity: _fade,
                child: Column(
                  children: [
                    Text(
                      'Welcome to Fynx',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Your personal finance co-pilot, built for how you actually spend.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isDark
                            ? AppColors.textOnDarkMuted
                            : AppColors.textOnLightMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxxl),
              for (final item in _highlights) ...[
                _HighlightCard(
                  icon: item.icon,
                  title: item.title,
                  description: item.description,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              const Spacer(flex: 2),
              PennyPrimaryButton(
                text: 'Get Started',
                trailingIcon: Icons.arrow_forward_rounded,
                onPressed: () => _getStarted(context),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _HighlightCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _HighlightCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.neon.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, color: AppColors.neon, size: AppIconSize.sm),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isDark
                        ? AppColors.textOnDarkMuted
                        : AppColors.textOnLightMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
