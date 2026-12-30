import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/widgets/forms/transaction_date_field.dart';
import '../../../../domain/entities/forwarded_sms.dart';
import '../../../widgets/account_currency.dart';

/// One forwarded or captured message, and what became of it.
class SmsHistoryTile extends StatelessWidget {
  const SmsHistoryTile({
    required this.record,
    required this.onApprove,
    required this.onDelete,
    super.key,
  });

  final ForwardedSmsEntity record;

  /// Only offered for a record still waiting: the two answers also on the
  /// notification, for anyone who swiped it away (audit M14).
  final ValueChanged<ForwardedSmsEntity> onApprove;
  final ValueChanged<ForwardedSmsEntity> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final waiting = record.status == ForwardedSmsStatus.pendingApproval;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        children: [
          // A Row, not a ListTile: at a large system font the amount and
          // date together took the whole tile width, and ListTile answers
          // that by throwing — the list did not overflow, it failed to lay
          // out at all (audit H8, CLAUDE.md §11).
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_icon, color: _colour(theme)),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        record.merchantName ?? 'Not a transaction',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        record.rawText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(child: _Amount(record: record)),
              ],
            ),
          ),
          if (waiting)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              // The note above the two answers, not beside them: at a
              // large system font the sentence and both buttons together
              // are wider than any phone (audit H8).
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Not logged yet — your balance is unchanged.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: AppSpacing.sm,
                    children: [
                      TextButton(
                        onPressed: () => onDelete(record),
                        child: const Text('Delete'),
                      ),
                      FilledButton(
                        onPressed: () => onApprove(record),
                        child: const Text('Approve'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  IconData get _icon => switch (record.status) {
    ForwardedSmsStatus.failed => Icons.error_outline_rounded,
    ForwardedSmsStatus.notTransaction => Icons.info_outline_rounded,
    ForwardedSmsStatus.pendingApproval => Icons.help_outline_rounded,
    ForwardedSmsStatus.parsed => Icons.check_circle_outline_rounded,
  };

  Color _colour(ThemeData theme) => switch (record.status) {
    ForwardedSmsStatus.failed => AppColors.danger,
    ForwardedSmsStatus.notTransaction => AppColors.warning,
    ForwardedSmsStatus.pendingApproval => AppColors.warning,
    ForwardedSmsStatus.parsed => AppColors.neon,
  };
}

class _Amount extends StatelessWidget {
  const _Amount({required this.record});

  final ForwardedSmsEntity record;

  @override
  Widget build(BuildContext context) {
    final amountMinor = record.amountMinor;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (amountMinor != null)
          Text(
            // In the account's own currency, not as a bare number
            // (audit H18).
            '${record.isIncome == true ? '+' : '-'} '
            '${context.money(amountMinor)}',
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: record.isIncome == true
                  ? AppColors.neon
                  : AppColors.danger,
            ),
          ),
        Text(
          transactionDateLabel(record.dateTime.toLocal()),
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
