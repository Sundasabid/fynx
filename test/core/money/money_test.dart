import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/money/money.dart';

void main() {
  group('Money.tryParse', () {
    test('reads whole numbers', () {
      expect(Money.tryParse('12'), 1200);
      expect(Money.tryParse('0'), 0);
      expect(Money.tryParse('1000000'), 100000000);
    });

    test('reads one and two decimal places', () {
      expect(Money.tryParse('12.5'), 1250);
      expect(Money.tryParse('12.50'), 1250);
      expect(Money.tryParse('12.05'), 1205);
      expect(Money.tryParse('0.01'), 1);
    });

    test('ignores grouping and padding the user typed', () {
      expect(Money.tryParse('1,250.75'), 125075);
      expect(Money.tryParse(' 1 250 '), 125000);
    });

    test('keeps the sign', () {
      expect(Money.tryParse('-12.50'), -1250);
      expect(Money.tryParse('+12.50'), 1250);
    });

    test('refuses more than two decimals rather than rounding them away', () {
      expect(Money.tryParse('12.345'), isNull);
      expect(Money.tryParse('12.999'), isNull);
    });

    test('refuses what is not a number', () {
      expect(Money.tryParse(null), isNull);
      expect(Money.tryParse(''), isNull);
      expect(Money.tryParse('   '), isNull);
      expect(Money.tryParse('abc'), isNull);
      expect(Money.tryParse('12.'), isNull);
      expect(Money.tryParse('.50'), isNull);
      expect(Money.tryParse('1.2.3'), isNull);
      expect(Money.tryParse('12-'), isNull);
    });

    test('refuses an amount past the cap', () {
      expect(Money.tryParse('1000000000.00'), Money.maxMinor);
      expect(Money.tryParse('1000000000.01'), isNull);
    });
  });

  group('Money.fromJson', () {
    test('takes an integer as minor units', () {
      expect(Money.fromJson(1250), 1250);
      expect(Money.fromJson(0), 0);
      expect(Money.fromJson(-1250), -1250);
    });

    test('takes a whole double as minor units too', () {
      // JSON has one number type: 1250 and 1250.0 are the same amount.
      expect(Money.fromJson(1250.0), 1250);
      expect(Money.fromJson(1250.4), 1250);
    });

    test('falls back when the value is missing or unreadable', () {
      expect(Money.fromJson(null), 0);
      expect(Money.fromJson('nonsense'), 0);
      expect(Money.fromJson(null, fallback: 500), 500);
      expect(Money.fromJson(double.nan), 0);
      expect(Money.fromJson(double.infinity), 0);
      expect(Money.fromJsonOrNull(null), isNull);
      expect(Money.fromJsonOrNull(1250), 1250);
    });

    test('reads a string of minor units', () {
      expect(Money.fromJson('1250'), 1250);
    });
  });

  group('Money.fromLegacyMajor', () {
    test('reads the old field as the major units it held', () {
      expect(Money.fromLegacyMajor(1250), 125000);
      expect(Money.fromLegacyMajor(1250.75), 125075);
      expect(Money.fromLegacyMajor(0), 0);
    });

    test('is not the same reading as fromJson, and must not be', () {
      // The field name says the unit. A reader that guessed from the value
      // would see a whole 1250.0 and answer 12.50 — wrong by a hundred on
      // every round figure, which is most of them.
      expect(Money.fromJson(1250.0), isNot(Money.fromLegacyMajor(1250.0)));
    });

    test('falls back when the value is missing or unreadable', () {
      expect(Money.fromLegacyMajor(null), 0);
      expect(Money.fromLegacyMajor('nonsense'), 0);
      expect(Money.fromLegacyMajor(double.nan), 0);
      expect(Money.fromLegacyMajorOrNull(null), isNull);
      expect(Money.fromLegacyMajorOrNull(12.5), 1250);
    });

    test('reads a string written the way a person would', () {
      expect(Money.fromLegacyMajor('1,250.75'), 125075);
    });
  });

  group('Money.format', () {
    test('shows two decimal places', () {
      expect(Money.format(1250), '12.50');
      expect(Money.format(1205), '12.05');
      expect(Money.format(0), '0.00');
      expect(Money.format(1), '0.01');
    });

    test('groups thousands', () {
      expect(Money.format(125075), '1,250.75');
      expect(Money.format(100000000), '1,000,000.00');
    });

    test('puts the sign before the symbol', () {
      expect(Money.format(-1250, symbol: '₨'), '-₨12.50');
      expect(Money.format(1250, symbol: '₨'), '₨12.50');
    });

    test('can leave the decimals out', () {
      expect(Money.format(125000, showDecimals: false), '1,250');
    });

    test('shortens large figures when asked', () {
      expect(Money.format(125000, compact: true), '1.3K');
      expect(Money.format(1500000, compact: true), '15.0K');
      expect(Money.format(10000000, compact: true), '1.00L');
      expect(Money.format(100000000000, compact: true), '100.00Cr');
      expect(Money.format(5000, compact: true), '50');
      expect(Money.format(5050, compact: true), '50.50');
    });
  });

  test('toInput gives back something tryParse reads as the same value', () {
    for (final minor in [0, 1, 1250, -1250, 125075, 100000000]) {
      expect(Money.tryParse(Money.toInput(minor)), minor);
    }
  });

  test('toMajorDouble and fromMajor are a pair', () {
    expect(Money.toMajorDouble(1250), 12.5);
    expect(Money.fromMajor(12.5), 1250);
    expect(Money.fromMajor(0.1 + 0.2), 30);
  });

  test('an int sum stays exact where a double sum would drift', () {
    final minor = List.filled(1000, 10); // 0.10 a thousand times
    expect(minor.fold<int>(0, (a, b) => a + b), 10000);

    final major = List.filled(1000, 0.10);
    expect(major.fold<double>(0, (a, b) => a + b), isNot(100.0));
  });

  test('the extension reads the same as the static call', () {
    expect(1250.asMoney(symbol: r'$'), Money.format(1250, symbol: r'$'));
    expect(1250.asMajorDouble, 12.5);
  });
}
