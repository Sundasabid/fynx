import 'package:flutter/material.dart';

import '../../../../core/utils/local_dates.dart';

/// The date the transaction happened, and the picker behind it.
///
/// Opening the picker used to be able to crash the screen: the extraction can
/// answer with a date in the future ("I'll pay next Friday"), the field took
/// it as read, and `showDatePicker` asserts that the initial date is not
/// after the last one (audit H23).
class ReviewDateField extends StatelessWidget {
  const ReviewDateField({
    required this.date,
    required this.onChanged,
    super.key,
  });

  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  /// How far back a transaction may be dated.
  static DateTime get earliest => DateTime(2020);

  /// A transaction cannot have happened later than today.
  static DateTime latest() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// [when], held inside the range the picker will accept.
  static DateTime clamp(DateTime when) {
    final local = when.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    final last = latest();
    if (day.isAfter(last)) return last;
    if (day.isBefore(earliest)) return earliest;
    return day;
  }

  @override
  Widget build(BuildContext context) {
    final shown = LocalDates.format(date, 'yyyy-MM-dd');

    return MergeSemantics(
      child: Semantics(
        button: true,
        label: 'Date, $shown. Change',
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: clamp(date),
              firstDate: earliest,
              lastDate: latest(),
            );
            if (picked != null) onChanged(picked);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: InputDecorator(
              decoration: const InputDecoration(),
              child: Text(shown),
            ),
          ),
        ),
      ),
    );
  }
}
