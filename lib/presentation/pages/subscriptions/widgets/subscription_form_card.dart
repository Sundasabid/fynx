import 'package:flutter/material.dart';

import '../../../../core/utils/local_dates.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/entities/subscription.dart';
import 'subscription_field_row.dart';

/// Name, billing cycle, category and next due date.
class SubscriptionFormCard extends StatelessWidget {
  const SubscriptionFormCard({
    required this.nameController,
    required this.cycle,
    required this.onCycleChanged,
    required this.categories,
    required this.category,
    required this.onCategoryChanged,
    required this.dueDate,
    required this.onPickDate,
    super.key,
  });

  final TextEditingController nameController;
  final BillingCycle cycle;
  final ValueChanged<BillingCycle> onCycleChanged;
  final List<String> categories;
  final String category;
  final ValueChanged<String> onCategoryChanged;
  final DateTime dueDate;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final valueStyle = TextStyle(
      fontWeight: FontWeight.w600,
      color: isDark ? Colors.white : Colors.black,
      fontSize: 16,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.cardColor.withValues(alpha: isDark ? 0.4 : 1.0),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            SubscriptionFieldRow(
              icon: Icons.subscriptions_rounded,
              label: 'Service Name',
              child: TextFormField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) =>
                    Validators.name(value, label: 'A service name'),
                style: valueStyle,
                decoration: const InputDecoration(
                  hintText: 'e.g., Netflix, Spotify',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
            const SubscriptionFieldDivider(),
            SubscriptionFieldRow(
              icon: Icons.autorenew_rounded,
              label: 'Billing Cycle',
              child: DropdownButtonHideUnderline(
                child: DropdownButton<BillingCycle>(
                  value: cycle,
                  dropdownColor: theme.cardColor,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  style: valueStyle,
                  items: [
                    for (final value in BillingCycle.values)
                      DropdownMenuItem(
                        value: value,
                        child: Text(value.name.toUpperCase()),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) onCycleChanged(value);
                  },
                ),
              ),
            ),
            const SubscriptionFieldDivider(),
            SubscriptionFieldRow(
              icon: Icons.category_rounded,
              label: 'Category',
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: category,
                  dropdownColor: theme.cardColor,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  style: valueStyle,
                  items: [
                    for (final name in categories)
                      DropdownMenuItem(value: name, child: Text(name)),
                  ],
                  onChanged: (value) {
                    if (value != null) onCategoryChanged(value);
                  },
                ),
              ),
            ),
            const SubscriptionFieldDivider(),
            _DueDateRow(
              dueDate: dueDate,
              onPickDate: onPickDate,
              valueStyle: valueStyle,
            ),
          ],
        ),
      ),
    );
  }
}

/// The date row, which opens the date picker.
///
/// A labelled button, not the bare `GestureDetector` it used to be: it is the
/// one row here that opens something, and a screen reader had no way to know
/// that, nor a sighted person any sign the tap landed (audit H22).
class _DueDateRow extends StatelessWidget {
  const _DueDateRow({
    required this.dueDate,
    required this.onPickDate,
    required this.valueStyle,
  });

  final DateTime dueDate;
  final VoidCallback onPickDate;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    final shown = LocalDates.format(dueDate, 'MMM dd, yyyy');

    return MergeSemantics(
      child: Semantics(
        button: true,
        label: 'Next due date, $shown. Change',
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPickDate,
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: SubscriptionFieldRow(
                icon: Icons.calendar_month_rounded,
                label: 'Next Due Date',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(shown, style: valueStyle),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
