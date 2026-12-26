import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/widgets/feedback/app_toast.dart';
import '../../../../core/widgets/penny_outline_button.dart';
import '../../../../core/widgets/penny_primary_button.dart';
import '../../../bloc/credit_score/credit_score_bloc.dart';
import '../../../bloc/credit_score/credit_score_event.dart';
import '../../../bloc/credit_score/credit_score_state.dart';

/// Explicit, opt-in consent step before anything is shared with a lending
/// partner. Nothing leaves the device until the user ticks the box and taps
/// Confirm — a single tap on the banner is not consent.
class LenderReferralSheet extends StatefulWidget {
  final int score;
  final String band;

  const LenderReferralSheet({
    super.key,
    required this.score,
    required this.band,
  });

  @override
  State<LenderReferralSheet> createState() => _LenderReferralSheetState();
}

class _LenderReferralSheetState extends State<LenderReferralSheet> {
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocConsumer<CreditScoreBloc, CreditScoreState>(
      listener: (context, state) {
        if (state is CreditScoreLoaded && state.referralSubmitted) {
          Navigator.pop(context);
          AppToast.success(
            context,
            'Request sent — a lending partner will reach out.',
          );
        }
      },
      builder: (context, state) {
        final isSubmitting =
            state is CreditScoreLoaded && state.isSubmittingReferral;

        return Container(
          padding: EdgeInsets.only(
            left: AppSpacing.xxl,
            right: AppSpacing.xxl,
            top: AppSpacing.xxl,
            bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xxl,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            // 28: intentional larger "hero" sheet radius, matches other bottom
            // sheets across the app (e.g. budget_planner_page, add_purchase_sheet).
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: AppSpacing.huge,
                    height: AppSpacing.xs,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                const Text(
                  'Connect with a lending partner?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Based on your Credit Score (${widget.score}, ${widget.band}), you may qualify for a personal loan. '
                  'If you continue, Penny will share the following with our lending partner:',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: isDark
                        ? AppColors.textOnDarkMuted
                        : AppColors.textOnLightMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _bullet(
                  isDark,
                  'Your Credit Score and its band (${widget.band})',
                ),
                _bullet(
                  isDark,
                  'A summary of your income, spending, and savings behaviour',
                ),
                _bullet(
                  isDark,
                  'Nothing else — no messages, no contacts, no raw transactions',
                ),
                const SizedBox(height: AppSpacing.xl),
                InkWell(
                  onTap: () => setState(() => _agreed = !_agreed),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: _agreed,
                          activeColor: AppColors.neon,
                          onChanged: (v) =>
                              setState(() => _agreed = v ?? false),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.md),
                            child: Text(
                              'I agree to share the above with a Penny lending partner for a loan offer.',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textOnLight,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PennyPrimaryButton(
                  text: 'Confirm & Connect Me',
                  onPressed: _agreed
                      ? () => context.read<CreditScoreBloc>().add(
                          const SubmitLenderReferral(),
                        )
                      : null,
                  isLoading: isSubmitting,
                ),
                const SizedBox(height: AppSpacing.sm),
                Center(
                  child: PennyGhostButton(
                    text: 'Not now',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _bullet(bool isDark, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: AppColors.neon,
            size: AppIconSize.dense,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.textOnDarkMuted
                    : AppColors.textOnLightMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
