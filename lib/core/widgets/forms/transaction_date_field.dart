import 'package:flutter/material.dart';

import '../../../config/themes/app_colors.dart';

/// Opens the date picker in Fynx's own colours, and hands back a date with
/// no time on it — or null if the user backed out.
///
/// One picker for what was the same twenty-two lines in Add Expense and Add
/// Income, byte for byte (CLAUDE.md DRY).
Future<DateTime?> pickTransactionDate(
  BuildContext context, {
  required DateTime initial,

  /// The latest date the caller will accept. The scanner passes today: a
  /// receipt for a purchase that has not happened yet is not a date the user
  /// meant to pick.
  DateTime? lastDate,
}) async {
  final now = DateTime.now();
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(now.year - 5),
    lastDate: lastDate ?? DateTime(now.year + 5),
    builder: (context, child) {
      final theme = Theme.of(context);
      return Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(primary: AppColors.neon),
        ),
        child: child!,
      );
    },
  );
  if (picked == null) return null;
  // The time is dropped on purpose: a transaction is dated, not timed, and
  // keeping the picker's midnight-or-now would make two entries on the same
  // day sort by when they were typed.
  return DateTime(picked.year, picked.month, picked.day);
}

/// How a transaction's date reads on a form: "Today, 4 Jan" or "4 Jan 2026".
String transactionDateLabel(DateTime date, {DateTime? today}) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final now = today ?? DateTime.now();
  final isToday =
      date.year == now.year && date.month == now.month && date.day == now.day;
  final month = months[date.month - 1];
  return isToday
      ? 'Today, ${date.day} $month'
      : '${date.day} $month ${date.year}';
}
