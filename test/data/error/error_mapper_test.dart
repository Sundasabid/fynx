// Audit reference: AUDIT_REPORT.md — H2.
//
// These two mappers are the single place backend errors become Failures. The
// rule they have to keep is the one in CLAUDE.md never-ignore #11: a user
// never sees server text. When Firestore is replaced, the HTTP half of this
// is the part that stays.
import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/data/error/firebase_error_mapper.dart';
import 'package:penny/data/error/http_error_mapper.dart';

void main() {
  group('FirebaseErrorMapper.map', () {
    test('passes a Failure straight through', () {
      const failure = UnauthorizedFailure(debugDetail: 'signed out');
      expect(FirebaseErrorMapper.map(failure), same(failure));
    });

    test('maps transport problems', () {
      expect(
        FirebaseErrorMapper.map(TimeoutException('too slow')),
        isA<TimeoutFailure>(),
      );
      expect(
        FirebaseErrorMapper.map(const SocketException('no route')),
        isA<NetworkFailure>(),
      );
    });

    test('permission-denied reads as being signed out, not as a rules error', () {
      final failure = FirebaseErrorMapper.map(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        ),
      );

      expect(failure, isA<UnauthorizedFailure>());
      expect(failure.userMessage, isNot(contains('permission')));
      expect(failure.debugDetail, contains('permission-denied'));
    });

    test('a wrong password and an unknown account read identically', () {
      final wrongPassword = FirebaseErrorMapper.map(
        FirebaseAuthException(code: 'wrong-password'),
      );
      final noSuchUser = FirebaseErrorMapper.map(
        FirebaseAuthException(code: 'user-not-found'),
      );

      // Anything else lets an attacker enumerate registered emails.
      expect(noSuchUser.userMessage, wrongPassword.userMessage);
    });

    test('an unrecognised code is Unknown, with the detail kept for logs', () {
      final failure = FirebaseErrorMapper.map(
        FirebaseAuthException(code: 'something-new', message: 'internal'),
      );

      expect(failure, isA<UnknownFailure>());
      expect(failure.debugDetail, contains('something-new'));
      expect(failure.userMessage, isNot(contains('something-new')));
    });
  });

  group('FirebaseErrorMapper.guard', () {
    test('returns Ok for a body that completes', () async {
      final result = await FirebaseErrorMapper.guard(() async => 42);
      expect(result, const Ok<int>(42));
    });

    test('returns Err for a body that throws', () async {
      final result = await FirebaseErrorMapper.guard<int>(
        () async => throw const SocketException('offline'),
      );
      expect(result.failureOrNull, isA<NetworkFailure>());
    });

    test('a body that never answers becomes a TimeoutFailure', () async {
      final result = await FirebaseErrorMapper.guard<int>(
        () => Completer<int>().future,
        timeout: const Duration(milliseconds: 10),
      );
      expect(result.failureOrNull, isA<TimeoutFailure>());
    });

    test('timeout: null waits for work the user is driving', () async {
      final result = await FirebaseErrorMapper.guard<int>(
        () => Future.delayed(const Duration(milliseconds: 30), () => 1),
        timeout: null,
      );
      expect(result, const Ok<int>(1));
    });
  });

  group('HttpErrorMapper.fromStatus', () {
    test('maps the status codes CLAUDE.md §5 calls out', () {
      expect(HttpErrorMapper.fromStatus(400), isA<ValidationFailure>());
      expect(HttpErrorMapper.fromStatus(422), isA<ValidationFailure>());
      expect(HttpErrorMapper.fromStatus(401), isA<UnauthorizedFailure>());
      expect(HttpErrorMapper.fromStatus(403), isA<UnauthorizedFailure>());
      expect(HttpErrorMapper.fromStatus(404), isA<NotFoundFailure>());
      expect(HttpErrorMapper.fromStatus(409), isA<ValidationFailure>());
      expect(HttpErrorMapper.fromStatus(500), isA<ServerFailure>());
      expect(HttpErrorMapper.fromStatus(503), isA<ServerFailure>());
      expect(HttpErrorMapper.fromStatus(418), isA<UnknownFailure>());
    });

    test('403 and 401 read differently to the user', () {
      expect(
        HttpErrorMapper.fromStatus(403).userMessage,
        isNot(HttpErrorMapper.fromStatus(401).userMessage),
      );
    });

    test('server text is kept for logs and never shown', () {
      final failure = HttpErrorMapper.fromStatus(
        500,
        debugDetail: 'relation "users" does not exist',
      );

      expect(failure.debugDetail, contains('relation "users"'));
      expect(failure.userMessage, isNot(contains('users')));
    });

    test('field errors reach the matching form field', () {
      final failure = HttpErrorMapper.fromStatus(
        422,
        fieldErrors: const {
          'email': ['Email is required.'],
        },
      );

      expect(
        (failure as ValidationFailure).errorsFor('email'),
        ['Email is required.'],
      );
    });
  });

  group('HttpErrorMapper.fromTransport', () {
    test('maps a dropped connection and an unparseable body', () {
      expect(
        HttpErrorMapper.fromTransport(const SocketException('reset')),
        isA<NetworkFailure>(),
      );
      expect(
        HttpErrorMapper.fromTransport(TimeoutException('slow')),
        isA<TimeoutFailure>(),
      );
      expect(
        HttpErrorMapper.fromTransport(const FormatException('not json')),
        isA<ServerFailure>(),
      );
    });
  });
}
