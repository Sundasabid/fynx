import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/widgets/penny_icon_button.dart';

/// The screen's title row, with the switch that picks the window.
class BalanceHeader extends StatelessWidget {
  const BalanceHeader({
    super.key,
    required this.monthOnly,
    required this.onChanged,
  });

  final bool monthOnly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        const PennyBackButton(),
        const SizedBox(width: AppSpacing.sm),
        // Expanded, not two Spacers around a bare Text: the title took its
        // full single-line width and pushed the switch off the right at a
        // large system font (audit M12).
        Expanded(
          child: Text(
            'Financial Overview',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        RangeSwitch(monthOnly: monthOnly, onChanged: onChanged),
      ],
    );
  }
}

/// A two-position switch: all time, or this month.
///
/// Not the shared [RangeToggle] chip, which is a different control for a
/// different place — that one sits on a coloured card and says one word.
/// This one is a sliding switch in a page header and shows both choices.
class RangeSwitch extends StatelessWidget {
  const RangeSwitch({
    super.key,
    required this.monthOnly,
    required this.onChanged,
  });

  final bool monthOnly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: monthOnly,
      label: monthOnly ? 'Showing this month' : 'Showing all time',
      hint: monthOnly ? 'Switch to all time' : 'Switch to this month',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onChanged(!monthOnly),
        // The switch is 32 high by design; the transparent padding brings the
        // tap area to 48 without changing how it looks (CLAUDE.md §11).
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Container(
            width: 100,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeInOut,
                  left: monthOnly ? 50 : 2,
                  top: 2,
                  bottom: 2,
                  child: Container(
                    width: 48,
                    decoration: BoxDecoration(
                      color: AppColors.neon,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                Row(
                  children: [
                    _Half(label: 'All', selected: !monthOnly),
                    _Half(label: 'Month', selected: monthOnly),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Half extends StatelessWidget {
  const _Half({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
