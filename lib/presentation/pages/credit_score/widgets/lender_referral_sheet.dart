import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../core/widgets/feedback/app_toast.dart';
import '../../../bloc/credit_score/credit_score_bloc.dart';
import '../../../bloc/credit_score/credit_score_event.dart';
import '../../../bloc/credit_score/credit_score_state.dart';

/// Explicit, opt-in consent step before anything is shared with a lending
/// partner. Nothing leaves the device until the user ticks the box and taps
/// Confirm — a single tap on the banner is not consent.
class LenderReferralSheet extends StatefulWidget {
  final int score;
  final String band;

  const LenderReferralSheet({super.key, required this.score, required this.band});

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
          AppToast.success(context, 'Request sent — a lending partner will reach out.');
        }
      },
      builder: (context, state) {
        final isSubmitting = state is CreditScoreLoaded && state.isSubmittingReferral;

        return Container(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Connect with a lending partner?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                Text(
                  'Based on your Credit Score (${widget.score}, ${widget.band}), you may qualify for a personal loan. '
                  'If you continue, Penny will share the following with our lending partner:',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: isDark ? const Color(0xFF98A2B3) : const Color(0xFF475467),
                  ),
                ),
                const SizedBox(height: 16),
                _bullet(isDark, 'Your Credit Score and its band (${widget.band})'),
                _bullet(isDark, 'A summary of your income, spending, and savings behaviour'),
                _bullet(isDark, 'Nothing else — no messages, no contacts, no raw transactions'),
                const SizedBox(height: 20),
                InkWell(
                  onTap: () => setState(() => _agreed = !_agreed),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: _agreed,
                          activeColor: AppColors.neon,
                          onChanged: (v) => setState(() => _agreed = v ?? false),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              'I agree to share the above with a Penny lending partner for a loan offer.',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white : const Color(0xFF101828),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: (_agreed && !isSubmitting)
                        ? () => context.read<CreditScoreBloc>().add(const SubmitLenderReferral())
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.neon,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.neon.withValues(alpha: 0.35),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Confirm & Connect Me', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Not now', style: TextStyle(color: Colors.grey)),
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_rounded, color: AppColors.neon, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? const Color(0xFF98A2B3) : const Color(0xFF475467),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
