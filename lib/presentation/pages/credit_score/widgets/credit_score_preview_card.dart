import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../app/di.dart';
import '../../../bloc/budget/budget_bloc.dart';
import '../../../bloc/credit_score/credit_score_bloc.dart';
import '../../../bloc/debt/debt_bloc.dart';
import '../../../bloc/transaction_bloc.dart';
import '../../../bloc/vault/vault_bloc.dart';
import '../../../bloc/credit_score/credit_score_state.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

/// Compact entry point shown on the Co-Pilot page — the score is visible
/// at a glance without adding a new nav tab or competing for attention.
class CreditScorePreviewCard extends StatelessWidget {
  const CreditScorePreviewCard({super.key});

  @override
  Widget build(BuildContext context) {
    // The card brings its own bloc rather than expecting the page around it
    // to have one: CreditScoreBloc is no longer global (audit M15), and this
    // card is the only thing on the Co-Pilot page that needs it.
    return BlocProvider<CreditScoreBloc>(
      create: (context) => CreditScoreBloc(
        transactionBloc: context.read<TransactionBloc>(),
        vaultBloc: context.read<VaultBloc>(),
        debtBloc: context.read<DebtBloc>(),
        budgetBloc: context.read<BudgetBloc>(),
        repository: di(),
      ),
      child: const _PreviewCardBody(),
    );
  }
}

class _PreviewCardBody extends StatelessWidget {
  const _PreviewCardBody();

  Color _colorFor(int score) {
    if (score >= 75) return AppColors.neon;
    if (score >= 50) return const Color(0xFFFDB022);
    if (score >= 25) return const Color(0xFFFF6B35);
    return const Color(0xFFF04438);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<CreditScoreBloc, CreditScoreState>(
      builder: (context, state) {
        final loaded = state is CreditScoreLoaded ? state : null;
        final score = loaded?.score;
        final hasData = score?.hasEnoughData ?? false;
        final color = hasData ? _colorFor(score!.overallScore) : Colors.grey;

        return InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: () => context.push(Routes.creditScore),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: hasData
                      ? Text(
                          '${score!.overallScore}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: color,
                          ),
                        )
                      : Icon(Icons.badge_rounded, color: color, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Credit Score',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF101828),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasData
                            ? '${score!.band} — see what\'s driving it'
                            : 'Keep using Penny to unlock this',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.grey),
              ],
            ),
          ),
        );
      },
    );
  }
}
