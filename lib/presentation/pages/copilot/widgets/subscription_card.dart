import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../bloc/copilot/copilot_state.dart';
import 'package:penny/core/money/money.dart';

class SubscriptionCard extends StatelessWidget {
  final List<DetectedSubscription> subscriptions;

  /// In minor units (paise). See [Money].
  final int totalFixedCostsMinor;

  const SubscriptionCard({
    super.key,
    required this.subscriptions,
    required this.totalFixedCostsMinor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (subscriptions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.subscriptions_rounded,
              color: Colors.grey.withValues(alpha: 0.4),
              size: 36,
            ),
            const SizedBox(height: 12),
            const Text(
              'No recurring expenses detected yet.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const Text(
              'Keep logging and Fynx will find patterns.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.autorenew_rounded,
                      color: AppColors.info,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'RECURRING EXPENSES',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: AppColors.info,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${Money.format(totalFixedCostsMinor)} PKR/avg',
                    style: TextStyle(
                      color: AppColors.info,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // One widget class per row rather than an inline closure, so a
          // row rebuilds on its own and carries a stable key (audit H6).
          // A builder would mean a nested scrollable inside the co-pilot's
          // own scroll view, which costs more than it saves for a list this
          // size; the detection itself caps how many there can be.
          ...subscriptions.map(
            (sub) => _SubscriptionRow(
              key: ValueKey<String>(sub.merchant),
              subscription: sub,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// One detected recurring expense.
class _SubscriptionRow extends StatelessWidget {
  const _SubscriptionRow({super.key, required this.subscription});

  final DetectedSubscription subscription;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = isDark ? Colors.white : const Color(0xFF101828);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                subscription.merchant[0].toUpperCase(),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.info,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subscription.merchant,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: onSurface,
                  ),
                ),
                Text(
                  '${subscription.occurrences} transactions',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          Text(
            '~${Money.format(subscription.avgAmountMinor)} PKR',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
