import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The Onyx rewards catalogue, as a preview of what the points are for.
///
/// It used to promise things the app cannot deliver (audit H21): someone who
/// saved 2,000 Onyx was told they could turn it into 5,000 PKR, and there is
/// no redemption endpoint, no `redemptions` table, no fulfilment of any kind,
/// no merchandise and no "Glass Theme" anywhere in Fynx.
///
/// What was decided, rather than quietly deleting the screen: cashback is real
/// money — it needs a payout rail, tax and identity checks before a figure can
/// be printed next to it — and the tee needs shipping. Neither is something
/// the app can grant, so no amount in rupees is shown and nothing here is
/// redeemable. Each tile is marked as not open yet, and the list says so in
/// words above it. The prices stay, because they are what the points are
/// being saved towards.
class OnyxRewardsList extends StatelessWidget {
  const OnyxRewardsList({super.key});

  static const List<
    ({String title, String subtitle, IconData icon, String price})
  >
  _rewards = [
    (
      title: 'Onyx Cashback',
      subtitle: 'Money back on what you save',
      icon: Icons.account_balance_wallet,
      price: '2,000 Onyx',
    ),
    (
      title: 'Premium Tee',
      subtitle: 'Limited edition Fynx merch',
      icon: Icons.monetization_on,
      price: '1,500 Onyx',
    ),
    (
      title: 'Glass Theme',
      subtitle: 'An extra look for the app',
      icon: Icons.auto_awesome,
      price: '500 Onyx',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _NotOpenYetNote(),
          const SizedBox(height: 16),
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

/// The one line that keeps the catalogue honest.
class _NotOpenYetNote extends StatelessWidget {
  const _NotOpenYetNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.schedule_rounded, size: 16, color: Colors.white38),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Redeeming is not open yet. Your Onyx keeps adding up until it is.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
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
    return Semantics(
      label: '$title, $subtitle, $price, not available yet',
      excludeSemantics: true,
      child: _tile(context),
    );
  }

  Widget _tile(BuildContext context) {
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
            // Not a neon outline any more: a pill the colour of every
            // button in the app reads as "tap to buy", and nothing here can
            // be bought yet.
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white24),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      price,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'SOON',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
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
