// Audit reference: AUDIT_REPORT.md — H2 (no Result/Failure layer).
//
// The Result type is what makes "a bloc cannot forget to handle an error"
// true, so these guard its contract rather than any one feature.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';

void main() {
  group('Result', () {
    const failure = NetworkFailure(debugDetail: 'SocketException: ...');

    test('Ok carries its value and no failure', () {
      const result = Ok<int>(7);

      expect(result.isOk, isTrue);
      expect(result.isErr, isFalse);
      expect(result.valueOrNull, 7);
      expect(result.failureOrNull, isNull);
      expect(result.valueOr(0), 7);
    });

    test('Err carries its failure and no value', () {
      const result = Err<int>(failure);

      expect(result.isOk, isFalse);
      expect(result.isErr, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.failureOrNull, failure);
      expect(result.valueOr(0), 0);
    });

    test('map transforms a value and carries a failure through untouched', () {
      expect(const Ok<int>(2).map((v) => v * 3), const Ok<int>(6));
      expect(
        const Err<int>(failure).map((v) => v * 3),
        const Err<int>(failure),
      );
    });

    test('fold collapses both branches', () {
      expect(const Ok<int>(2).fold((v) => 'ok $v', (f) => 'err'), 'ok 2');
      expect(const Err<int>(failure).fold((v) => 'ok $v', (f) => 'err'), 'err');
    });

    test('two results with the same contents are equal', () {
      expect(const Ok<int>(1), const Ok<int>(1));
      expect(const Err<int>(failure), const Err<int>(failure));
      expect(const Ok<int>(1), isNot(const Ok<int>(2)));
    });

    test('a pattern-matching switch is exhaustive with just Ok and Err', () {
      String describe(Result<int> result) => switch (result) {
        Ok(:final value) => 'value $value',
        Err(:final failure) => 'failure ${failure.userMessage}',
      };

      expect(describe(const Ok(4)), 'value 4');
      expect(
        describe(const Err(failure)),
        'failure No internet connection. Please try again.',
      );
    });
  });

  group('Failure', () {
    test('every failure has a short message with no backend detail in it', () {
      const failures = <Failure>[
        NetworkFailure(debugDetail: 'SocketException: host lookup failed'),
        TimeoutFailure(debugDetail: 'TimeoutException after 0:00:20'),
        UnauthorizedFailure(debugDetail: 'permission-denied: rules'),
        EmailNotVerifiedFailure(email: 'user@example.com'),
        ValidationFailure(debugDetail: 'invalid-argument'),
        NotFoundFailure(debugDetail: 'cloud_firestore/not-found'),
        ServerFailure(debugDetail: 'quota exceeded, see the AI dashboard'),
        UnknownFailure(debugDetail: 'Exception: something odd'),
      ];

      for (final failure in failures) {
        expect(failure.userMessage, isNotEmpty);
        expect(
          failure.userMessage,
          isNot(contains(failure.debugDetail ?? '\u0000')),
          reason: '${failure.runtimeType} leaks its debug detail to the user',
        );
      }
    });

    test('a validation failure can address one form field', () {
      const failure = ValidationFailure(
        message: 'An account already exists for this email.',
        fieldErrors: {
          'email': ['An account already exists for this email.'],
        },
      );

      expect(failure.errorsFor('email'), hasLength(1));
      expect(failure.errorsFor('password'), isEmpty);
    });

    test('a 403 does not tell a signed-in user to sign in again', () {
      const forbidden = UnauthorizedFailure(
        message: "You don't have permission to do that.",
      );

      expect(forbidden.userMessage, isNot(contains('sign in')));
      expect(const UnauthorizedFailure().userMessage, contains('sign in'));
    });
  });
}
