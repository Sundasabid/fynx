// Audit reference: SECURITY_AUDIT.md — Section 1 (Signup), password strength
// and email format validation.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/utils/validators.dart';

void main() {
  group('Validators.isValidEmail', () {
    test('accepts well-formed emails', () {
      expect(Validators.isValidEmail('user@example.com'), isTrue);
      expect(Validators.isValidEmail('a.b+c@sub.example.co.uk'), isTrue);
    });

    test('rejects malformed emails', () {
      expect(Validators.isValidEmail('not-an-email'), isFalse);
      expect(Validators.isValidEmail('missing-domain@'), isFalse);
      expect(Validators.isValidEmail('@missing-local.com'), isFalse);
      expect(Validators.isValidEmail('spaces in@example.com'), isFalse);
    });
  });

  group('Validators.passwordStrengthError', () {
    test('rejects short passwords even if otherwise complex', () {
      expect(Validators.passwordStrengthError('Ab1'), isNotNull);
    });

    test('rejects an 8+ char password that is digits-only (the old bar)', () {
      expect(Validators.passwordStrengthError('12345678'), isNotNull);
    });

    test('rejects passwords missing an uppercase/lowercase/number', () {
      expect(Validators.passwordStrengthError('alllowercase1'), isNotNull);
      expect(Validators.passwordStrengthError('ALLUPPERCASE1'), isNotNull);
      expect(Validators.passwordStrengthError('NoNumbersHere'), isNotNull);
    });

    test('accepts a password meeting all requirements', () {
      expect(Validators.passwordStrengthError('Sup3rSecret'), isNull);
    });
  });

  group('notEmpty', () {
    test('faults a blank value and names the field', () {
      expect(
        Validators.notEmpty('', label: 'A merchant'),
        'A merchant is required.',
      );
      expect(Validators.notEmpty(null), 'This field is required.');
    });

    test('faults whitespace, which is not an answer', () {
      expect(Validators.notEmpty('   '), isNotNull);
    });

    test('accepts any real value', () {
      expect(Validators.notEmpty('Imtiaz'), isNull);
    });
  });

  group('email', () {
    test('faults a blank address', () {
      expect(Validators.email(''), 'An email address is required.');
    });

    test('faults a malformed address', () {
      expect(Validators.email('ali@'), 'Enter a valid email address.');
    });

    test('accepts a valid address, trimmed', () {
      expect(Validators.email('  ali@example.com '), isNull);
    });
  });

  group('newPassword', () {
    test('faults a blank password', () {
      expect(Validators.newPassword(''), 'A password is required.');
    });

    test('faults a weak one with the strength rule message', () {
      expect(
        Validators.newPassword('short'),
        Validators.passwordStrengthError('short'),
      );
    });

    test('accepts a strong one', () {
      expect(Validators.newPassword('Sup3rSecret'), isNull);
    });
  });

  group('passwordGiven', () {
    test('faults a blank password', () {
      expect(Validators.passwordGiven(''), 'Your password is required.');
    });

    test('accepts a weak one, because signing in is not choosing one', () {
      expect(Validators.passwordGiven('abc'), isNull);
    });
  });

  group('matchesPassword', () {
    test('faults a blank confirmation', () {
      expect(
        Validators.matchesPassword('', 'Sup3rSecret'),
        'Confirm your password.',
      );
    });

    test('faults a mismatch', () {
      expect(
        Validators.matchesPassword('Sup3rSecre', 'Sup3rSecret'),
        'The two passwords do not match.',
      );
    });

    test('accepts a match', () {
      expect(Validators.matchesPassword('Sup3rSecret', 'Sup3rSecret'), isNull);
    });
  });

  group('name', () {
    test('faults a blank name', () {
      expect(Validators.name('', label: 'A person'), 'A person is required.');
    });

    test('faults one shorter than the minimum', () {
      expect(Validators.name('A'), 'A name must be at least 2 characters.');
    });

    test('faults one past the maximum', () {
      expect(
        Validators.name('x' * 61),
        'A name must be 60 characters or fewer.',
      );
    });

    test('measures the trimmed value', () {
      expect(Validators.name('  A  '), isNotNull);
      expect(Validators.name('  Ali  '), isNull);
    });
  });

  group('amount', () {
    test('faults a blank amount', () {
      expect(Validators.amount(''), 'An amount is required.');
    });

    test('faults text that is not a number', () {
      expect(Validators.amount('abc'), 'Enter an amount like 250 or 250.50.');
    });

    test('faults three decimal places, as Money.tryParse does', () {
      expect(Validators.amount('12.345'), isNotNull);
    });

    test('faults zero and negatives', () {
      expect(Validators.amount('0'), 'An amount must be more than zero.');
      expect(Validators.amount('-50'), 'An amount must be more than zero.');
    });

    test('accepts the shapes a user actually types', () {
      for (final typed in ['250', '250.5', '250.50', '1,250.75']) {
        expect(Validators.amount(typed), isNull, reason: typed);
      }
    });
  });

  group('optionalAmount', () {
    test('accepts a blank value', () {
      expect(Validators.optionalAmount(''), isNull);
      expect(Validators.optionalAmount(null), isNull);
    });

    test('still faults a bad value that was given', () {
      expect(Validators.optionalAmount('abc'), isNotNull);
    });
  });

  group('dayOfMonth', () {
    test('faults a blank day', () {
      expect(Validators.dayOfMonth(''), 'A billing day is required.');
    });

    test('faults something that is not a number', () {
      expect(Validators.dayOfMonth('first'), 'Enter a day as a number.');
    });

    test('faults a day past 28, which February does not have', () {
      expect(Validators.dayOfMonth('30'), 'Enter a day between 1 and 28.');
      expect(Validators.dayOfMonth('0'), 'Enter a day between 1 and 28.');
    });

    test('accepts the edges', () {
      expect(Validators.dayOfMonth('1'), isNull);
      expect(Validators.dayOfMonth('28'), isNull);
    });
  });

  group('maxLength', () {
    test('faults text past the ceiling', () {
      expect(
        Validators.maxLength('x' * 11, maximum: 10, label: 'A note'),
        'A note must be 10 characters or fewer.',
      );
    });

    test('accepts text at the ceiling, and nothing at all', () {
      expect(Validators.maxLength('x' * 10, maximum: 10), isNull);
      expect(Validators.maxLength(null, maximum: 10), isNull);
    });
  });
}
