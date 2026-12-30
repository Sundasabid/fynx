import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/currency_helper.dart';

/// One currency in the single-choice list on the currency screen.
///
/// Announced as a radio in the group it belongs to, with its selected state
/// and the full name a screen reader needs; it used to be a bare
/// [GestureDetector] drawing a dot, which says nothing to anyone who cannot
/// see the dot and gives no touch feedback either (CLAUDE.md §11, audit H30).
///
/// While the save for this row is in flight the dot becomes a spinner and
/// [onTap] is dropped, so the write cannot be started twice.
class CurrencyOptionCard extends StatelessWidget {
  const CurrencyOptionCard({
    required this.code,
    required this.selected,
    required this.onTap,
    this.saving = false,
    super.key,
  });

  /// The ISO code, e.g. `PKR`.
  final String code;

  /// True for the currency the account is set to right now.
  final bool selected;

  /// True while this row's change is being written.
  final bool saving;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final symbol = CurrencyHelper.getSymbol(code);
    final name = CurrencyHelper.getName(code);

    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        selected: selected,
        label: saving ? '$code, $name, saving' : '$code, $name',
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: saving ? null : onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                color: selected
                    ? AppColors.neon.withValues(alpha: 0.08)
                    : (isDark
                          ? Colors.white.withValues(alpha: 0.02)
                          : Colors.black.withValues(alpha: 0.02)),
                border: Border.all(
                  color: selected
                      ? AppColors.neon.withValues(alpha: 0.6)
                      : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  _SymbolTile(symbol: symbol, selected: selected),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          code,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: isDark
                                ? Colors.white
                                : AppColors.textOnLight,
                            letterSpacing: 0.5,
                          ),
                        ),
                        // Upper case for the look, while the screen reader
                        // gets the natural-case name from the Semantics
                        // label above: letter-by-letter spelling of
                        // "P-A-K-I-S-T-A-N-I" helps nobody.
                        Text(
                          name.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white38 : Colors.black38,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (saving)
                    const SizedBox(
                      width: AppIconSize.dense,
                      height: AppIconSize.dense,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.neon,
                      ),
                    )
                  else if (selected)
                    const Icon(
                      Icons.circle,
                      color: AppColors.neon,
                      size: AppIconSize.dense,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The rounded square holding the currency's symbol.
class _SymbolTile extends StatelessWidget {
  const _SymbolTile({required this.symbol, required this.selected});

  final String symbol;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.neon
            : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.05)),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        symbol,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w900,
          color: selected
              ? Colors.white
              : (isDark ? Colors.white70 : Colors.black87),
        ),
      ),
    );
  }
}
