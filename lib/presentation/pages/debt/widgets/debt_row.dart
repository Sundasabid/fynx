import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/local_dates.dart';
import '../../../../core/widgets/penny_outline_button.dart';
import '../../../../domain/entities/debt.dart';
import '../../../widgets/account_currency.dart';

/// One debt, with what can be done about it.
class DebtRow extends StatelessWidget {
  const DebtRow({
    required this.debt,
    required this.onRemind,
    required this.onSettle,
    super.key,
  });

  final DebtEntity debt;

  /// Null when there is no number to remind on, or the debt is one the person
  /// owes rather than one they are owed.
  final VoidCallback? onRemind;
  final VoidCallback onSettle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLended = debt.type == DebtType.lended;
    final color = isLended ? AppColors.neon : Colors.orangeAccent;
    final ink = isDark ? Colors.white : Colors.black;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ink.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _DirectionBadge(isLended: isLended, color: color),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.personName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      LocalDates.format(debt.dateTime, 'MMM dd, yyyy'),
                      style: TextStyle(
                        color: ink.withValues(alpha: 0.38),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Flexible rather than a bare Text: at a large system font the
              // amount is wide enough to push the row off the screen, and it
              // is the one part that must stay readable, so it wraps instead
              // of being clipped (audit M12).
              Flexible(
                child: Text(
                  context.money(debt.amountMinor),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              if (onRemind != null)
                PennyOutlineButton(
                  text: 'REMIND',
                  onPressed: onRemind,
                  fullWidth: false,
                  leading: const Icon(
                    Icons.message_rounded,
                    color: AppColors.neon,
                    size: AppIconSize.dense,
                  ),
                ),
              PennyOutlineButton(
                text: 'SETTLE',
                onPressed: onSettle,
                fullWidth: false,
                leading: Icon(
                  Icons.check_circle_outline_rounded,
                  color: isDark ? Colors.white70 : Colors.black54,
                  size: AppIconSize.dense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DirectionBadge extends StatelessWidget {
  const _DirectionBadge({required this.isLended, required this.color});

  final bool isLended;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: isLended ? 'Lent out' : 'Borrowed',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(
            isLended
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            color: color,
            size: 20,
          ),
        ),
      ),
    );
  }
}
