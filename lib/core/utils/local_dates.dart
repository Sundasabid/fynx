import 'package:intl/intl.dart';

/// Formats a timestamp for display, in the phone's own time zone.
///
/// Every date the API sends is UTC, and every entity keeps it that way
/// (`dateTime.toUtc()` in the DTOs), so a screen that formats one straight
/// off the entity shows the wrong time — and, for anything logged within the
/// offset of midnight, the wrong *day*. In Pakistan (UTC+5) a transaction
/// entered at 2 a.m. was listed under the day before.
///
/// Screens call this instead of `DateFormat(...).format(x)` so that
/// converting is not something each one has to remember (CLAUDE.md §5).
/// Passing an already-local [DateTime] — a date the person picked in a
/// calendar, say — is safe: `toLocal()` on a local value changes nothing.
class LocalDates {
  LocalDates._();

  /// `DateFormat` parses its pattern on construction, and these are called
  /// from list item builds. One instance per pattern, built once.
  ///
  /// Safe to keep for the life of the process because Fynx ships a single
  /// locale; a second locale would have to key this by locale as well.
  static final Map<String, DateFormat> _formats = {};

  static DateFormat _formatFor(String pattern) =>
      _formats[pattern] ??= DateFormat(pattern);

  /// [when] rendered with [pattern], in local time.
  static String format(DateTime when, String pattern) =>
      _formatFor(pattern).format(when.toLocal());

  /// `24 Dec 2026`.
  static String day(DateTime when) => format(when, 'd MMM yyyy');

  /// `24 Dec 2026 • 9:30 AM`.
  static String dayAndTime(DateTime when) =>
      format(when, 'd MMM yyyy • h:mm a');

  /// Local midnight of [when]'s day, for grouping and for comparing two
  /// timestamps as dates. Comparing UTC days would put a late-evening entry
  /// in the next day's group.
  static DateTime startOfLocalDay(DateTime when) {
    final local = when.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Whether two timestamps fall on the same day where the person is.
  static bool sameLocalDay(DateTime a, DateTime b) =>
      startOfLocalDay(a) == startOfLocalDay(b);
}
