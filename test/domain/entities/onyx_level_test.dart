// The Challenge Hub card printed a hardcoded 'GOLD TIER' while the Onyx
// screen it links to computed STRATEGIST / VISIONARY / FINANCIAL LEGEND from
// the same point total. One rule, one class, one set of tests.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/onyx_level.dart';

void main() {
  test('a new account is on level 1, not level 0', () {
    const level = OnyxLevel(0);

    expect(level.number, 1);
    expect(level.pointsIntoLevel, 0);
    expect(level.progress, 0);
    expect(level.pointsToNextLevel, 500);
  });

  test('a level lasts 500 points', () {
    expect(const OnyxLevel(499).number, 1);
    expect(const OnyxLevel(500).number, 2);
    expect(const OnyxLevel(999).number, 2);
    expect(const OnyxLevel(1000).number, 3);
  });

  test('progress and what is left always add up to a level', () {
    for (final points in [0, 1, 250, 499, 500, 777, 4999, 12345]) {
      final level = OnyxLevel(points);
      expect(
        level.pointsIntoLevel + level.pointsToNextLevel,
        OnyxLevel.pointsPerLevel,
        reason: 'at $points points',
      );
      expect(level.progress, inInclusiveRange(0, 1));
    }
  });

  test('the rank is the one the Onyx screen shows', () {
    expect(const OnyxLevel(0).name, 'STRATEGIST');
    expect(const OnyxLevel(1999).name, 'STRATEGIST');
    expect(const OnyxLevel(2000).name, 'VISIONARY'); // level 5
    expect(const OnyxLevel(4499).name, 'VISIONARY');
    expect(const OnyxLevel(4500).name, 'FINANCIAL LEGEND'); // level 10
    expect(const OnyxLevel(50000).name, 'FINANCIAL LEGEND');
  });

  test('a negative total reads as nothing earned, not as a negative bar', () {
    const level = OnyxLevel(-40);

    expect(level.points, 0);
    expect(level.number, 1);
    expect(level.progress, 0);
    expect(level.name, 'STRATEGIST');
  });

  test('two equal totals are the same level', () {
    expect(const OnyxLevel(600), const OnyxLevel(600));
    expect(const OnyxLevel(600), isNot(const OnyxLevel(601)));
  });
}
