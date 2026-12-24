import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/utils/app_logger.dart';

/// `AppLogger.describe` is the one way a value may reach a log line, so what
/// it gives back must never contain the value itself (audit L9).
void main() {
  group('AppLogger.describe', () {
    test('an SMS body becomes a length, not its text', () {
      const body =
          'Your card ending 4421 was debited PKR 2,350.00 at NIKE KARACHI.';

      final described = AppLogger.describe(body);

      expect(described, 'String(len ${body.length})');
      expect(described, isNot(contains('4421')));
      expect(described, isNot(contains('2,350')));
      expect(described, isNot(contains('NIKE')));
    });

    test('an amount becomes its type, not its figure', () {
      expect(AppLogger.describe(2350.75), 'num');
      expect(AppLogger.describe(2350.75), isNot(contains('2350')));
    });

    test('a list and a map become counts', () {
      expect(AppLogger.describe(['a', 'b', 'c']), contains('n 3'));
      expect(AppLogger.describe({'merchant': 'NIKE'}), 'Map(n 1)');
      expect(AppLogger.describe({'merchant': 'NIKE'}), isNot(contains('NIKE')));
    });

    test('null is said plainly', () {
      expect(AppLogger.describe(null), 'null');
    });

    test('anything else becomes its type name', () {
      expect(AppLogger.describe(DateTime(2026, 12, 24)), 'DateTime');
      expect(AppLogger.describe(DateTime(2026, 12, 24)), isNot(contains('26')));
    });
  });
}
