import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/forms/transaction_date_field.dart';
import '../../../../domain/entities/forwarded_sms.dart';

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
          ListTile(
            leading: Icon(_icon, color: _colour(theme)),
            title: Text(record.merchantName ?? 'Not a transaction'),
            subtitle: Text(
              record.rawText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _Amount(record: record),
          ),
          if (waiting)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Not logged yet — your balance is unchanged.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.warning,
                      ),
                    ),
                  ),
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
            '${record.isIncome == true ? '+' : '-'} '
            '${Money.format(amountMinor)}',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: record.isIncome == true
                  ? AppColors.neon
                  : AppColors.danger,
            ),
          ),
        Text(
          transactionDateLabel(record.dateTime.toLocal()),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
