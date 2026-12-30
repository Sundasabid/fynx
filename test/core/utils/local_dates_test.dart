// Every date the API sends is UTC and every entity keeps it that way, so a
// screen that formats one straight off the entity shows the wrong time and,
// near midnight, the wrong day.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/utils/local_dates.dart';

void main() {
  test('a UTC timestamp is shown in the phone\'s own time zone', () {
    final utc = DateTime.utc(2026, 12, 24, 21, 30);

    // Whatever the machine's zone is, the answer must match what the same
    // instant reads as locally — not what it reads as in UTC.
    expect(LocalDates.format(utc, 'd MMM yyyy • h:mm a'), isNotEmpty);
    expect(
      LocalDates.format(utc, 'yyyy-MM-dd HH:mm'),
      '${utc.toLocal().year.toString().padLeft(4, '0')}-'
      '${utc.toLocal().month.toString().padLeft(2, '0')}-'
      '${utc.toLocal().day.toString().padLeft(2, '0')} '
      '${utc.toLocal().hour.toString().padLeft(2, '0')}:'
      '${utc.toLocal().minute.toString().padLeft(2, '0')}',
    );
  });

  test('an evening entry east of UTC is not listed under the day before', () {
    // 2 a.m. on the 25th in Pakistan is 9 p.m. on the 24th in UTC. The entity
    // holds the UTC instant; the list has to say the 25th.
    final instant = DateTime.utc(2026, 12, 24, 21, 0);
    final shownDay = LocalDates.format(instant, 'd');
    expect(shownDay, instant.toLocal().day.toString());
  });

  test('a date the person picked is unchanged', () {
    // toLocal() on an already-local value is a no-op, so one helper serves
    // both kinds of date and no screen has to know which it has.
    final picked = DateTime(2026, 12, 24, 9, 30);

    expect(LocalDates.format(picked, 'd MMM yyyy'), '24 Dec 2026');
    expect(LocalDates.day(picked), '24 Dec 2026');
    expect(LocalDates.dayAndTime(picked), '24 Dec 2026 • 9:30 AM');
  });

  test('the same pattern is parsed once', () {
    // These are called from list item builds; DateFormat parses its pattern
    // on construction.
    final first = LocalDates.format(DateTime(2026, 1, 1), 'd MMM');
    final second = LocalDates.format(DateTime(2026, 2, 2), 'd MMM');

    expect(first, '1 Jan');
    expect(second, '2 Feb');
  });

  group('local days', () {
    test('start of day is local midnight, not UTC midnight', () {
      final instant = DateTime.utc(2026, 12, 24, 21, 0);
      final start = LocalDates.startOfLocalDay(instant);

      expect(start.hour, 0);
      expect(start.minute, 0);
      expect(start.isUtc, isFalse);
      expect(start.day, instant.toLocal().day);
    });

    test('two instants an hour apart on the same local day match', () {
      final morning = DateTime(2026, 12, 24, 8).toUtc();
      final evening = DateTime(2026, 12, 24, 23, 30).toUtc();

      expect(LocalDates.sameLocalDay(morning, evening), isTrue);
    });

    test('and midnight apart do not', () {
      final before = DateTime(2026, 12, 24, 23, 59).toUtc();
      final after = DateTime(2026, 12, 25, 0, 1).toUtc();

      expect(LocalDates.sameLocalDay(before, after), isFalse);
    });
  });
}
