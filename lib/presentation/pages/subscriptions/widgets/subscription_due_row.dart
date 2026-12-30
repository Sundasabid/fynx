import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/subscription.dart';
import '../../../widgets/account_currency.dart';

/// One tracked bill: what it costs, when it is next due, and Mark paid.
class SubscriptionDueRow extends StatelessWidget {
  const SubscriptionDueRow({
    required this.subscription,
    required this.isMarking,
    required this.onMarkPaid,
    super.key,
  });

  final SubscriptionEntity subscription;

  /// Whether this bill's payment is being written now.
  final bool isMarking;

  /// Null while any bill on the screen is being marked, so two taps cannot
  /// log the same payment twice.
  final VoidCallback? onMarkPaid;

  @override
  Widget build(BuildContext context) {
    final days = subscription.daysUntilDue();
    final status = _DueStatus.forDays(days);
    final amount = context.money(subscription.amountMinor);
    final due = DateFormat.yMMMd().format(subscription.nextDueDate.toLocal());

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: status.colour.withValues(alpha: 0.5),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: status.colour.withValues(alpha: 0.1),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: status.colour.withValues(alpha: 0.2),
                child: Icon(Icons.autorenew, color: status.colour),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Semantics(
                  // container, or the annotation would merge upwards into
                  // the row and swallow the button's own label with it.
                  container: true,
                  label:
                      '${subscription.name}, $amount, ${status.spoken}, $due',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        subscription.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        status.label,
                        style: TextStyle(
                          color: status.colour,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        due,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    amount,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  _MarkPaidButton(
                    name: subscription.name,
                    isMarking: isMarking,
                    onPressed: onMarkPaid,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Logs the payment. Writes an expense, so it goes quiet while it runs.
class _MarkPaidButton extends StatelessWidget {
  const _MarkPaidButton({
    required this.name,
    required this.isMarking,
    required this.onPressed,
  });

  final String name;
  final bool isMarking;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isMarking;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: isMarking ? 'Logging the payment' : 'Mark $name paid',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Container(
            // A 10pt label in a 4pt padding was a 20 high tap target. The
            // pill keeps its size; the box around it reaches 48 (CLAUDE.md
            // §11).
            constraints: const BoxConstraints(minWidth: 88, minHeight: 48),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(left: 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.neon.withValues(alpha: enabled ? 0.1 : 0.04),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: AppColors.neon.withValues(alpha: enabled ? 1 : 0.4),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: isMarking
                    ? const SizedBox(
                        height: 12,
                        width: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.neon,
                        ),
                      )
                    : Text(
                        'MARK PAID',
                        style: TextStyle(
                          color: AppColors.neon.withValues(
                            alpha: enabled ? 1 : 0.4,
                          ),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How near a bill is, in words a person would use.
class _DueStatus {
  const _DueStatus(this.label, this.colour);

  /// "Due in 1 days" was what the screen said the day before a bill fell
  /// due, and an overdue bill said only "OVERDUE" without saying for how
  /// long.
  factory _DueStatus.forDays(int days) {
    if (days < 0) {
      final late = -days;
      return _DueStatus(
        late == 1 ? 'Overdue by a day' : 'Overdue by $late days',
        Colors.redAccent,
      );
    }
    if (days == 0) return const _DueStatus('Due today', Colors.redAccent);
    if (days == 1) return const _DueStatus('Due tomorrow', Colors.amber);
    if (days <= 3) return _DueStatus('Due in $days days', Colors.amber);
    return _DueStatus('Due in $days days', AppColors.neon);
  }

  final String label;
  final Color colour;

  /// The same thing, without the shouting, for a screen reader.
  String get spoken => label.toLowerCase();
}
