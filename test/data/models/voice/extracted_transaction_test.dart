import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/data/models/voice/extracted_transaction.dart';

/// The wire shape changed with the move off Supabase: snake_case keys and a
/// major-unit `amount` became the house style — camelCase and `amountMinor` —
/// and the server now guarantees the amount rather than leaving it nullable.
void main() {
  group('ExtractedTransaction.fromJson', () {
    test('parses a fully-populated record', () {
      final e = ExtractedTransaction.fromJson({
        'transcript': 'do hazar Karim ko, cash',
        'amountMinor': 200000,
        'merchant': 'Karim',
        'category': 'Food',
        'paymentMethod': 'cash',
        'dateTime': '2026-12-20T10:00:00.000Z',
        'isIncome': false,
        'notes': null,
        'confidence': 0.92,
      });

      expect(e.transcript, 'do hazar Karim ko, cash');
      expect(e.amountMinor, 200000);
      expect(e.merchant, 'Karim');
      expect(e.categoryGuess, 'Food');
      expect(e.paymentMethodGuess, 'cash');
      expect(e.dateTime, DateTime.utc(2026, 12, 20, 10).toLocal());
      expect(e.isIncome, isFalse);
      expect(e.confidence, 0.92);
    });

    test('leaves unspoken fields null rather than guessing', () {
      final e = ExtractedTransaction.fromJson({
        'transcript': 'paanch sou',
        'amountMinor': 50000,
        'confidence': 0.6,
      });

      expect(e.amountMinor, 50000);
      expect(e.merchant, isNull);
      expect(e.categoryGuess, isNull);
      expect(e.paymentMethodGuess, isNull);
      expect(e.dateTime, isNull);
      expect(e.notes, isNull);
      // Money going out is the common case and the safe default: a missing
      // flag must not turn a payment into income on the dashboard.
      expect(e.isIncome, isFalse);
    });

    test('isIncome true means money came in', () {
      final e = ExtractedTransaction.fromJson({
        'transcript': 'Ali sy paanch sou mily',
        'amountMinor': 50000,
        'isIncome': true,
        'confidence': 0.7,
      });

      expect(e.isIncome, isTrue);
    });

    test('a missing confidence is zero and a missing transcript is empty', () {
      final e = ExtractedTransaction.fromJson({'amountMinor': 1});

      expect(e.confidence, 0);
      expect(e.transcript, '');
    });

    group('the amount is read strictly', () {
      // The review screen fills the amount field from this and the person
      // confirms it. A zero or a blank where a real figure should be is the
      // one error they would not catch.
      test('a decimal amount fails the read', () {
        expect(
          () => ExtractedTransaction.fromJson({
            'transcript': 'x',
            'amountMinor': 12.5,
          }),
          throwsA(isA<ServerFailure>()),
        );
      });

      test('a missing amount fails the read', () {
        expect(
          () => ExtractedTransaction.fromJson({'transcript': 'x'}),
          throwsA(isA<ServerFailure>()),
        );
      });

      test('a string amount fails the read', () {
        expect(
          () => ExtractedTransaction.fromJson({'amountMinor': '50000'}),
          throwsA(isA<ServerFailure>()),
        );
      });
    });

    test('an unparseable date is dropped, not thrown', () {
      // The server already checked it, so this means the wire format moved;
      // the screen defaults to today and shows the date for correction.
      final e = ExtractedTransaction.fromJson({
        'amountMinor': 50000,
        'dateTime': 'last Tuesday',
      });

      expect(e.dateTime, isNull);
    });
  });
}
