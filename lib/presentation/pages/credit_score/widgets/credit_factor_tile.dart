import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/credit_score.dart';

class CreditFactorTile extends StatelessWidget {
  final CreditFactor factor;
  const CreditFactorTile({super.key, required this.factor});

  static const Map<CreditFactorType, IconData> _icons = {
    CreditFactorType.incomeRegularity: Icons.trending_up_rounded,
    CreditFactorType.spendingDiscipline: Icons.pie_chart_rounded,
    CreditFactorType.savingsRate: Icons.savings_rounded,
    CreditFactorType.billReliability: Icons.receipt_long_rounded,
    CreditFactorType.debtExposure: Icons.account_balance_rounded,
  };

  Color _colorFor(int score) {
    if (score >= 75) return AppColors.neon;
    if (score >= 50) return AppColors.warning;
    if (score >= 25)
      return const Color(
        0xFFFF6B35,
      ); // distinct low-tier orange, intentionally between warning and danger
    return AppColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final score = factor.score;
    final color = score != null ? _colorFor(score) : Colors.grey;
    final weightPct = (factor.weight * 100).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _icons[factor.type] ?? Icons.circle,
                color: color,
                size: AppIconSize.dense,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  factor.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: isDark ? Colors.white : AppColors.textOnLight,
                  ),
                ),
              ),
              Text(
                '$weightPct% weight',
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (factor.insufficientData || score == null)
            Text(
              factor.insight,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
                fontStyle: FontStyle.italic,
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: score / 100,
                minHeight: 8,
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              factor.insight,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.3,
                color: isDark
                    ? AppColors.textOnDarkMuted
                    : AppColors.textOnLightMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
