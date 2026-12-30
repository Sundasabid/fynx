// lib/src/core/widgets/transaction_item.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:penny/core/money/money.dart';
import '../../../domain/entities/transaction.dart';
import '../../config/themes/app_colors.dart';
import '../../config/themes/app_dimens.dart';
import '../../config/themes/theme_surfaces.dart';
import '../../presentation/bloc/auth/auth_bloc.dart';
import '../utils/currency_helper.dart';
import '../utils/local_dates.dart';

class TransactionItem extends StatelessWidget {
  final TransactionEntity tx;
  final VoidCallback? onDelete;

  const TransactionItem({super.key, required this.tx, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final userCurrency = context.select(
      (AuthBloc bloc) => bloc.state.user.currency ?? 'PKR',
    );
    final symbol = CurrencyHelper.getSymbol(userCurrency);

    final isIncome = tx.isIncome;
    final amountPrefix = isIncome ? '+' : '-';
    final amountColor = isIncome
        ? (isDark ? AppColors.neonSoft : AppColors.neonDark)
        : (isDark ? Colors.white : AppColors.textOnLight);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: theme.cardSurface,
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
              ),
            ),
            child: Icon(
              _iconForCategory(tx.category),
              size: 20,
              color: isDark ? AppColors.neon : AppColors.neonDark,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tx.merchant,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),

                    // Receipt badge
                    if (tx.source == TransactionSource.receipt)
                      Container(
                        margin: const EdgeInsets.only(left: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.neon.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.neon.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          'Receipt',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: AppColors.neon,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  // Local, not UTC: a transaction entered at 2 a.m. in
                  // Pakistan is held as 9 p.m. the day before, and this row
                  // used to name that earlier day (CLAUDE.md §5).
                  '${LocalDates.format(tx.dateTime, 'MMM d')} • '
                  '${tx.category} • ${tx.paymentMethod}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isDark
                        ? AppColors.textOnDarkMuted
                        : AppColors.textOnLightMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$amountPrefix $symbol ${Money.format(tx.amountMinor)}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: amountColor,
                ),
              ),
              if (onDelete != null)
                IconButton(
                  // Named, because a bare bin icon in a list row tells a
                  // screen reader nothing about what it would delete.
                  tooltip: 'Delete this transaction',
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: isDark
                        ? Colors.red.withValues(alpha: 0.7)
                        : Colors.red,
                  ),
                  // `EdgeInsets.zero` with an unbounded BoxConstraints and
                  // a compact density left an 18x18 target — for a
                  // destructive action, in a scrolling list, right next to
                  // the amount (CLAUDE.md §11).
                  //
                  // The icon is still 18. The hit area is 48x48, which the
                  // constraints state outright rather than leaving to
                  // `tapTargetSize`: a compact visual density shrinks the
                  // padded area back below 48, and the two together reached
                  // 40.
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _iconForCategory(String c) {
    switch (c.toLowerCase()) {
      case 'groceries':
        return Icons.shopping_basket_rounded;
      case 'dining':
        return Icons.restaurant_rounded;
      case 'transport':
        return Icons.directions_car_rounded;
      case 'shopping':
        return Icons.shopping_bag_rounded;
      case 'utilities':
        return Icons.bolt_rounded;
      default:
        return Icons.category_rounded;
    }
  }
}
