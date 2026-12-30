import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import 'receipt_card.dart';

/// Shown when the account has no receipts at all.
///
/// Deliberately not scrollable: it is handed to `SliverFillRemaining`, which
/// gives it at least the viewport's height and lets it be taller, so the
/// gallery's own scroll view carries it at a large font size. A child that
/// scrolled itself would be a second viewport, and a viewport has no
/// intrinsic height to give — the layout throws.
class GalleryEmpty extends StatelessWidget {
  const GalleryEmpty({required this.onScan, super.key});

  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.neon.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                size: 40,
                color: AppColors.neon,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Snap your receipts',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              // No hard line break: where the line falls is the layout's to
              // decide, and a fixed one leaves a short orphan on a wide
              // screen and a ragged wrap at a large font size.
              'No receipts found. Track your spending by scanning your '
              'physical receipts.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isDark
                    ? AppColors.textOnDarkMuted
                    : AppColors.textOnLightMuted,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onScan,
              icon: const Icon(Icons.add_a_photo_rounded),
              label: const Text('Scan Now'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shape of the grid, drawn while the first page is on its way.
///
/// Laid out by hand rather than with a [GridView] for the reason given on
/// [GalleryEmpty]: this is the child of a `SliverFillRemaining`, and a
/// scrollable there asserts "RenderViewport does not support returning
/// intrinsic dimensions" in debug and collapses to nothing in release — the
/// skeleton the gallery shipped with never appeared.
class GalleryLoadingGrid extends StatelessWidget {
  const GalleryLoadingGrid({super.key});

  static const double _gap = 16;
  static const int _rows = 3;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // The same shape the real tiles will have, so the grid does not jump
    // when the receipts arrive.
    final ratio = ReceiptCard.tileAspectRatio(context);
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
    );

    return Semantics(
      label: 'Loading receipts',
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(_gap),
        child: Column(
          children: [
            for (var row = 0; row < _rows; row++) ...[
              if (row > 0) const SizedBox(height: _gap),
              Row(
                children: [
                  Expanded(
                    child: AspectRatio(aspectRatio: ratio, child: tile),
                  ),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: AspectRatio(aspectRatio: ratio, child: tile),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
