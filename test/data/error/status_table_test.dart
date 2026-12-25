// Audit reference: AUDIT_REPORT.md — H2.
//
// DioErrorMapper is the single place a backend error becomes a Failure. The
// rule it has to keep is CLAUDE.md never-ignore #11: a user never sees
// server text.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/data/error/dio_error_mapper.dart';

void main() {
  group('DioErrorMapper.fromStatus', () {
    test('maps the status codes CLAUDE.md §5 calls out', () {
      expect(DioErrorMapper.fromStatus(400), isA<ValidationFailure>());
      expect(DioErrorMapper.fromStatus(422), isA<ValidationFailure>());
      expect(DioErrorMapper.fromStatus(401), isA<UnauthorizedFailure>());
      expect(DioErrorMapper.fromStatus(403), isA<UnauthorizedFailure>());
      expect(DioErrorMapper.fromStatus(404), isA<NotFoundFailure>());
      expect(DioErrorMapper.fromStatus(409), isA<ConflictFailure>());
      expect(DioErrorMapper.fromStatus(500), isA<ServerFailure>());
      expect(DioErrorMapper.fromStatus(503), isA<ServerFailure>());
      expect(DioErrorMapper.fromStatus(418), isA<UnknownFailure>());
    });

    test('403 and 401 read differently to the user', () {
      expect(
        DioErrorMapper.fromStatus(403).userMessage,
        isNot(DioErrorMapper.fromStatus(401).userMessage),
      );
    });

    test('server text is kept for logs and never shown', () {
      final failure = DioErrorMapper.fromStatus(
        500,
        debugDetail: 'relation "users" does not exist',
      );

      expect(failure.debugDetail, contains('relation "users"'));
      expect(failure.userMessage, isNot(contains('users')));
    });

    test('field errors reach the matching form field', () {
      final failure = DioErrorMapper.fromStatus(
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

  group('DioErrorMapper.fromTransport', () {
    test('maps a dropped connection and an unparseable body', () {
      expect(
        DioErrorMapper.fromTransport(const SocketException('reset')),
        isA<NetworkFailure>(),
      );
      expect(
        DioErrorMapper.fromTransport(TimeoutException('slow')),
        isA<TimeoutFailure>(),
      );
      expect(
        DioErrorMapper.fromTransport(const FormatException('not json')),
        isA<ServerFailure>(),
      );
    });
  });
}
