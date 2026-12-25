import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/ai_action.dart';
import 'package:penny/domain/usecases/chat/validate_ai_action.dart';

/// Audit C2, the app's half.
///
/// The server has already checked a proposal against the user's real
/// categories and their real rows. What is tested here is the app reading
/// that proposal *strictly* — the types and the units it is about to put in
/// front of someone with a Confirm button under them — and refusing rather
/// than defaulting when something is missing.
///
/// A default is the dangerous outcome, not a refusal: a zero where an amount
/// should be looks like a real figure in a confirmation sheet.
AiActionValidation _read(String tool, Map<String, dynamic> args) =>
    AiActionValidator.readProposal(toolName: tool, args: args);

void main() {
  group('unknown and malformed proposals', () {
    test('an unknown tool is refused', () {
      expect(_read('drop_everything', {}), isA<AiActionRejected>());
    });

    test('empty args are refused rather than throwing', () {
      for (final tool in [
        'add_transaction',
        'delete_transaction',
        'add_budget',
        'update_income',
      ]) {
        expect(() => _read(tool, {}), returnsNormally, reason: tool);
        expect(_read(tool, {}), isA<AiActionRejected>(), reason: tool);
      }
    });

    test('a refusal carries something a person can read', () {
      final rejected = _read('nonsense', {}) as AiActionRejected;

      expect(rejected.reason, isNotEmpty);
      // Shown in the chat, so it has to read as the assistant speaking, not
      // as a validator reporting a field name.
      expect(rejected.reason, isNot(contains('args')));
    });
  });

  group('add_transaction', () {
    Map<String, dynamic> args({
      Object? amountMinor = 45050,
      Object? category = 'Dining',
      Object? isIncome = false,
      Object? merchant = 'Student Biryani',
    }) => {
      'amountMinor': amountMinor,
      'category': category,
      'isIncome': isIncome,
      'merchant': merchant,
    };

    test('is read into an action the sheet can describe', () {
      final accepted = _read('add_transaction', args()) as AiActionAccepted;
      final action = accepted.action as AddTransactionAction;

      expect(action.amountMinor, 45050);
      expect(action.category, 'Dining');
      expect(action.isIncome, isFalse);
      expect(action.merchant, 'Student Biryani');
      expect(action.toolName, 'add_transaction');
    });

    test('a double amount is refused: the units disagree', () {
      // Paise are whole numbers on the wire. A double means one side is
      // sending major units, which is the mistake that turns 450.50 into
      // 4.50 or 45,050.
      expect(
        _read('add_transaction', args(amountMinor: 450.5)),
        isA<AiActionRejected>(),
      );
    });

    test('zero, negative and absurd amounts are refused', () {
      for (final amount in [
        0,
        -1,
        AiActionValidator.maxAmountMinor + 1,
        '45050',
        null,
      ]) {
        expect(
          _read('add_transaction', args(amountMinor: amount)),
          isA<AiActionRejected>(),
          reason: '$amount',
        );
      }
    });

    test('the cap itself is allowed', () {
      expect(
        _read(
          'add_transaction',
          args(amountMinor: AiActionValidator.maxAmountMinor),
        ),
        isA<AiActionAccepted>(),
      );
    });

    test('a missing or empty category is refused', () {
      for (final category in [null, '', '   ', 7]) {
        expect(
          _read('add_transaction', args(category: category)),
          isA<AiActionRejected>(),
          reason: '$category',
        );
      }
    });

    test('a category is not re-checked against a local list', () {
      // The server matched it against the user's real categories and sent
      // back their spelling. Refusing here over a stale local cache would
      // block a change the server already accepted.
      expect(
        _read('add_transaction', args(category: 'A Brand New Category')),
        isA<AiActionAccepted>(),
      );
    });

    test('a non-boolean income flag is refused, not guessed', () {
      // Guessing would turn a payment into income on the dashboard.
      for (final flag in [null, 'false', 0]) {
        expect(
          _read('add_transaction', args(isIncome: flag)),
          isA<AiActionRejected>(),
          reason: '$flag',
        );
      }
    });

    group('the merchant', () {
      String merchantOf(Object? raw) {
        final accepted =
            _read('add_transaction', args(merchant: raw)) as AiActionAccepted;
        return (accepted.action as AddTransactionAction).merchant;
      }

      test('is kept as written when it is ordinary text', () {
        expect(merchantOf('Student Biryani'), 'Student Biryani');
      });

      test('loses newlines, which could forge a line of the context block', () {
        expect(merchantOf('Shop\nAmount: 99999'), 'Shop Amount: 99999');
      });

      test('loses control characters', () {
        expect(merchantOf('Sh\u0000op\u007F'), 'Sh op');
      });

      test('is capped rather than refused', () {
        expect(
          merchantOf('A' * 200),
          hasLength(AiActionValidator.maxMerchantLength),
        );
      });

      test('falls back rather than refusing the whole transaction', () {
        // A cosmetic field must never turn one down.
        expect(merchantOf('   '), AiActionValidator.defaultMerchant);
        expect(merchantOf(42), AiActionValidator.defaultMerchant);
        expect(merchantOf(null), AiActionValidator.defaultMerchant);
      });
    });
  });

  group('delete_transaction', () {
    Map<String, dynamic> args({
      Object? transactionId = 'tx-1',
      Object? amountMinor = 125050,
      Object? isIncome = false,
    }) => {
      'transactionId': transactionId,
      'amountMinor': amountMinor,
      'isIncome': isIncome,
      'merchant': 'Imtiaz',
    };

    test('is read into a destructive action', () {
      final accepted = _read('delete_transaction', args()) as AiActionAccepted;
      final action = accepted.action as DeleteTransactionAction;

      expect(action.transactionId, 'tx-1');
      expect(action.amountMinor, 125050);
      expect(action.merchant, 'Imtiaz');
      // So the sheet can be styled as a deletion rather than an addition.
      expect(action.isDestructive, isTrue);
    });

    test('a missing or blank id is refused', () {
      for (final id in [null, '', '   ', 7]) {
        expect(
          _read('delete_transaction', args(transactionId: id)),
          isA<AiActionRejected>(),
          reason: '$id',
        );
      }
    });

    test('a missing amount is refused rather than shown as zero', () {
      // "Delete this transaction?" over a blank amount is a confirmation
      // nobody can give meaningfully.
      expect(
        _read('delete_transaction', args(amountMinor: null)),
        isA<AiActionRejected>(),
      );
    });

    test('a missing income flag is refused', () {
      expect(
        _read('delete_transaction', args(isIncome: null)),
        isA<AiActionRejected>(),
      );
    });
  });

  group('add_budget', () {
    test('is read into an action with the limit in paise', () {
      final accepted =
          _read('add_budget', {'category': 'Dining', 'limitMinor': 500000})
              as AiActionAccepted;
      final action = accepted.action as AddBudgetAction;

      expect(action.category, 'Dining');
      expect(action.limitMinor, 500000);
    });

    test('a limit of zero or less is refused', () {
      for (final limit in [0, -1, null]) {
        expect(
          _read('add_budget', {'category': 'Dining', 'limitMinor': limit}),
          isA<AiActionRejected>(),
          reason: '$limit',
        );
      }
    });
  });

  group('update_income', () {
    test('is read into an action with the figure in paise', () {
      final accepted =
          _read('update_income', {'monthlyIncomeMinor': 15000000})
              as AiActionAccepted;

      expect(
        (accepted.action as UpdateIncomeAction).monthlyIncomeMinor,
        15000000,
      );
    });

    test('zero is allowed, which is how someone clears it', () {
      expect(
        _read('update_income', {'monthlyIncomeMinor': 0}),
        isA<AiActionAccepted>(),
      );
    });

    test('a negative or unbounded figure is refused', () {
      // Every budget percentage, insight and credit-score factor is derived
      // from this number.
      for (final income in [
        -1,
        AiActionValidator.maxMonthlyIncomeMinor + 1,
        '15000000',
        15000000.5,
        null,
      ]) {
        expect(
          _read('update_income', {'monthlyIncomeMinor': income}),
          isA<AiActionRejected>(),
          reason: '$income',
        );
      }
    });

    test('it is flagged for emphasis even though it deletes nothing', () {
      final accepted =
          _read('update_income', {'monthlyIncomeMinor': 1}) as AiActionAccepted;

      expect(accepted.action.isDestructive, isTrue);
    });
  });
}
