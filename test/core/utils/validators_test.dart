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
}
