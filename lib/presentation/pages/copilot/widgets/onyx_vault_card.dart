import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../domain/entities/onyx_level.dart';

/// The Onyx total, the level it sits in, and a tap through to the Onyx
/// screen.
///
/// Was a [GestureDetector] around a decorated box: no ripple, and nothing
/// told a screen reader it could be tapped, on a card whose only purpose is
/// to be tapped. The rank beneath the bar came from [OnyxLevel] now, instead
/// of the fixed `GOLD TIER` every account used to see (audit H16).
class OnyxVaultCard extends StatelessWidget {
  const OnyxVaultCard({required this.points, required this.onTap, super.key});

  final int points;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final level = OnyxLevel(points);
    const radius = BorderRadius.all(Radius.circular(28));

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [AppColors.darkCard, Colors.black]
              : const [AppColors.darkBg, AppColors.darkCard],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.neon.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(color: Colors.white10),
      ),
      child: Material(
        type: MaterialType.transparency,
        // One node, announced as a button: an [InkWell] carries the tap
        // action but not the button trait, and without the merge the total,
        // the rank and the progress line are read as four unrelated scraps
        // beside an unlabelled button.
        child: MergeSemantics(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  // The footer spaces its two labels apart, which needs the full
                  // width rather than a shrink-wrapped column.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _VaultHeader(),
                    const SizedBox(height: 20),
                    _VaultTotal(points: level.points),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: level.progress,
                        backgroundColor: Colors.white10,
                        color: AppColors.neon,
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _VaultFooter(level: level),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VaultHeader extends StatelessWidget {
  const _VaultHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.neon.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.dark_mode_rounded,
                  color: AppColors.neon,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const Flexible(
                child: Text(
                  'ONYX VAULT',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.arrow_forward_ios_rounded,
          color: Colors.white24,
          size: 14,
        ),
      ],
    );
  }
}

class _VaultTotal extends StatelessWidget {
  const _VaultTotal({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    // A [Wrap], not a [Row]: at a large system font the 42-point figure and
    // its unit no longer fit on one line, and wrapping beats clipping the
    // person's own total.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(
          '$points',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 42,
            fontWeight: FontWeight.w900,
            letterSpacing: -1,
          ),
        ),
        const Text(
          'ONYX',
          style: TextStyle(
            color: AppColors.neon,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _VaultFooter extends StatelessWidget {
  const _VaultFooter({required this.level});

  final OnyxLevel level;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runSpacing: 4,
      spacing: 12,
      children: [
        Text(
          '${level.pointsToNextLevel} more to level ${level.number + 1}',
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          level.name,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 10,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
