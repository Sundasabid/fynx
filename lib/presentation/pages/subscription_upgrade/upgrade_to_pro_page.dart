import 'package:flutter/material.dart';
import 'package:safepay_checkout/safepay_payment_gateway.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_primary_button.dart';
import '../../../data/services/supabase_functions_client.dart';

/// Starts a real Safepay checkout for Fynx Premium. The tracker/auth-token
/// pair this screen needs comes from the `create-subscription-checkout`
/// Edge Function (never generated client-side — the charge amount and the
/// Safepay secret key both stay server-side). `onPaymentCompleted` is UX
/// feedback only; the user's `subscriptionTier` only actually flips once
/// the `safepay-webhook` function verifies the payment server-side, which
/// the live Firestore user stream picks up automatically — no refresh
/// needed here.
class UpgradeToProPage extends StatefulWidget {
  const UpgradeToProPage({super.key});

  @override
  State<UpgradeToProPage> createState() => _UpgradeToProPageState();
}

class _UpgradeToProPageState extends State<UpgradeToProPage> {
  bool _startingCheckout = false;

  static const _features = [
    ('Unlimited Voice & OCR scans', Icons.all_inclusive_rounded),
    ('Fynx AI Co-Pilot — full access', Icons.auto_awesome_rounded),
    ('AI Financial Health Score & Forecast', Icons.insights_rounded),
    ('Subscription Radar', Icons.radar_rounded),
    ('Weekly Challenges & Onyx Jewels', Icons.emoji_events_rounded),
    ('CreditIQ Score', Icons.credit_score_rounded),
    ('Download & Export', Icons.download_rounded),
  ];

  Future<void> _startCheckout() async {
    setState(() => _startingCheckout = true);
    try {
      final result = await SupabaseFunctionsClient.invoke('create-subscription-checkout');
      final tracker = result['tracker'] as String?;
      final tbt = result['tbt'] as String?;
      final environment = result['environment'] as String?;

      if (tracker == null || tbt == null) {
        throw Exception('Checkout session was not created.');
      }
      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SafepayCheckout(
            environment: environment == 'production'
                ? SafePayEnvironment.production
                : SafePayEnvironment.sandbox,
            tracker: tracker,
            tbt: tbt,
            successUrl: 'https://fynx.app/payment/success',
            failUrl: 'https://fynx.app/payment/failed',
            onPaymentCompleted: () {
              if (mounted) {
                AppToast.success(context, 'Payment received! Unlocking premium...');
              }
            },
            onPaymentFailed: () {
              if (mounted) {
                AppToast.error(context, 'Payment was not completed.');
              }
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Could not start checkout. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _startingCheckout = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Fynx Premium'), centerTitle: true),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.neon.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  size: 56,
                  color: AppColors.neon,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Unlock everything in Fynx',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: AppSpacing.xxl),
            for (final feature in _features)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface2 : AppColors.lightSurface2,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(feature.$2, color: AppColors.neon, size: AppIconSize.sm),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        feature.$1,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            PennyPrimaryButton(
              text: 'Subscribe',
              leadingIcon: Icons.workspace_premium_rounded,
              isLoading: _startingCheckout,
              onPressed: _startingCheckout ? null : _startCheckout,
            ),
          ],
        ),
      ),
    );
  }
}
