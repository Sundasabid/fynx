import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/forms/server_field_errors.dart';

void main() {
  group('ServerFieldErrors.from', () {
    test('carries the messages of a validation failure', () {
      final errors = ServerFieldErrors.from(
        const ValidationFailure(
          fieldErrors: {
            'email': ['Email is already taken.'],
          },
        ),
      );

      expect(errors['email'], 'Email is already taken.');
      expect(errors.isNotEmpty, isTrue);
    });

    test('says nothing for a failure that is about no one field', () {
      for (final failure in const <Failure>[
        NetworkFailure(),
        ServerFailure(),
        UnauthorizedFailure(),
      ]) {
        expect(ServerFieldErrors.from(failure).isEmpty, isTrue);
      }
    });

    test('says nothing when there is no failure at all', () {
      expect(ServerFieldErrors.from(null).isEmpty, isTrue);
    });

    test('shows the first message when a field has several', () {
      final errors = ServerFieldErrors.from(
        const ValidationFailure(
          fieldErrors: {
            'password': ['Too short.', 'Needs a number.'],
          },
        ),
      );

      expect(errors['password'], 'Too short.');
    });

    test('treats a field with an empty message list as having none', () {
      const errors = ServerFieldErrors({'email': []});

      expect(errors['email'], isNull);
    });
  });

  group('guard', () {
    test('shows the server message instead of the local one', () {
      const errors = ServerFieldErrors({
        'email': ['Email is already taken.'],
      });

      final validator = errors.guard(
        'email',
        (_) => 'Enter a valid email address.',
      );

      expect(validator('ali@example.com'), 'Email is already taken.');
    });

    test('falls back to the local rule for a field the server did not fault', () {
      const errors = ServerFieldErrors({
        'email': ['Email is already taken.'],
      });

      final validator = errors.guard('password', (v) => v!.isEmpty ? 'Required.' : null);

      expect(validator(''), 'Required.');
      expect(validator('hunter2'), isNull);
    });

    test('passes when there is no server message and no local rule', () {
      expect(const ServerFieldErrors().guard('email')('anything'), isNull);
    });
  });

  group('without', () {
    test('drops the message for the field the user edited', () {
      const errors = ServerFieldErrors({
        'email': ['Email is already taken.'],
        'fullName': ['Too short.'],
      });

      final after = errors.without('email');

      expect(after['email'], isNull);
      expect(after['fullName'], 'Too short.', reason: 'other fields untouched');
    });

    test('returns the same set when the field has no message', () {
      const errors = ServerFieldErrors({
        'email': ['Email is already taken.'],
      });

      expect(identical(errors.without('password'), errors), isTrue);
    });

    test('does not mutate the original', () {
      const errors = ServerFieldErrors({
        'email': ['Email is already taken.'],
      });

      errors.without('email');

      expect(errors['email'], 'Email is already taken.');
    });
  });

  group('unmatched', () {
    test('returns the messages for fields the form does not show', () {
      const errors = ServerFieldErrors({
        'email': ['Email is already taken.'],
        'referralCode': ['That code has expired.'],
      });

      expect(errors.unmatched({'email', 'password'}), ['That code has expired.']);
    });

    test('returns nothing when the form handles every faulted field', () {
      const errors = ServerFieldErrors({
        'email': ['Email is already taken.'],
      });

      expect(errors.unmatched({'email'}), isEmpty);
    });
  });

  group('equality', () {
    test('two sets with the same messages are equal', () {
      expect(
        const ServerFieldErrors({
          'email': ['Taken.'],
        }),
        const ServerFieldErrors({
          'email': ['Taken.'],
        }),
      );
    });

    test('differing messages are not equal', () {
      expect(
        const ServerFieldErrors({
          'email': ['Taken.'],
        }),
        isNot(
          const ServerFieldErrors({
            'email': ['Invalid.'],
          }),
        ),
      );
    });

    test('a differing field count is not equal', () {
      expect(
        const ServerFieldErrors({
          'email': ['Taken.'],
        }),
        isNot(
          const ServerFieldErrors({
            'email': ['Taken.'],
            'password': ['Short.'],
          }),
        ),
      );
    });
  });
}
