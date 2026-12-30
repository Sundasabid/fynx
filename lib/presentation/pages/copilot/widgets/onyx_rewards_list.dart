import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The Onyx rewards catalogue.
///
/// **This list promises things the app cannot deliver — see AUDIT_REPORT.md
/// H21, which is waiting on a product decision.** There is no redemption
/// endpoint in the backend, no `redemptions` table, no fulfilment of any
/// kind, no merchandise and no "Glass Theme" anywhere in the app. Someone who
/// saves 2,000 Onyx is being told they can turn it into 5,000 PKR, and they
/// cannot. It is left exactly as it reads, rather than quietly reworded or
/// quietly deleted, because what happens to a promise of money is not a
/// decision to take in a refactor.
///
/// The one thing changed here: the tiles no longer sit under a neon
/// "VIEW ALL" that was a `Text` and did nothing at all.
class OnyxRewardsList extends StatelessWidget {
  const OnyxRewardsList({super.key});

  static const List<
    ({String title, String subtitle, IconData icon, String price})
  >
  _rewards = [
    (
      title: 'Onyx Cashback',
      subtitle: 'Convert to 5,000 PKR',
      icon: Icons.account_balance_wallet,
      price: '2,000 Onyx',
    ),
    (
      title: 'Premium Tee',
      subtitle: 'Limited Edition Fynx Merch',
      icon: Icons.monetization_on,
      price: '1,500 Onyx',
    ),
    (
      title: 'Glass Theme',
      subtitle: 'Unlock Ultra-Premium UI',
      icon: Icons.auto_awesome,
      price: '500 Onyx',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          for (final reward in _rewards) ...[
            _RewardTile(
              title: reward.title,
              subtitle: reward.subtitle,
              icon: reward.icon,
              price: reward.price,
            ),
            if (reward != _rewards.last) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.price,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String price;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.neon.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(icon, color: AppColors.neon),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: AppColors.neon.withValues(alpha: 0.5),
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  price,
                  style: const TextStyle(
                    color: AppColors.neon,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain heading over a section of the Onyx screen.
class OnyxSectionHeader extends StatelessWidget {
  const OnyxSectionHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 16),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
