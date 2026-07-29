import 'package:flutter_test/flutter_test.dart';
import 'package:penny/data/models/voice/extracted_transaction.dart';

void main() {
  group('ExtractedTransaction.fromJson', () {
    test('parses a fully-populated response', () {
      final e = ExtractedTransaction.fromJson({
        'transcript': 'two thousand rupees to Karim, cash',
        'amount': 2000,
        'merchant_or_payee': 'Karim',
        'category': 'food',
        'payment_method': 'cash',
        'transaction_type': 'debit',
        'date_mentioned': null,
        'notes': null,
        'confidence': 0.92,
      });

      expect(e.transcript, 'two thousand rupees to Karim, cash');
      expect(e.amount, 2000.0);
      expect(e.merchantOrPayee, 'Karim');
      expect(e.categoryGuess, 'food');
      expect(e.paymentMethodGuess, 'cash');
      expect(e.isIncome, isFalse);
      expect(e.confidence, 0.92);
    });

    test('leaves unspoken fields null rather than guessing', () {
      final e = ExtractedTransaction.fromJson({
        'transcript': 'five hundred rupees',
        'amount': 500,
        'confidence': 0.6,
      });

      expect(e.amount, 500.0);
      expect(e.merchantOrPayee, isNull);
      expect(e.categoryGuess, isNull);
      expect(e.paymentMethodGuess, isNull);
      expect(e.transactionType, isNull);
      expect(e.isIncome, isFalse); // null transaction_type defaults to expense
    });

    test('transaction_type "credit" maps to isIncome true', () {
      final e = ExtractedTransaction.fromJson({
        'transcript': 'received five hundred from Ali',
        'transaction_type': 'credit',
        'confidence': 0.7,
      });
      expect(e.isIncome, isTrue);
    });

    test('missing confidence defaults to 0.0, missing transcript to empty string', () {
      final e = ExtractedTransaction.fromJson({});
      expect(e.confidence, 0.0);
      expect(e.transcript, '');
    });
  });
}
