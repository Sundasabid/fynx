import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/data/error/dio_error_mapper.dart';

/// A response as the server would really send it, envelope and all.
DioException _http(
  int status, {
  Object? body,
  String path = '/transactions',
  String method = 'GET',
}) {
  final options = RequestOptions(path: path, method: method);
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<Object?>(
      requestOptions: options,
      statusCode: status,
      data: body,
    ),
  );
}

DioException _transport(DioExceptionType type, {Object? error}) => DioException(
  requestOptions: RequestOptions(path: '/transactions'),
  type: type,
  error: error,
);

void main() {
  group('status codes map to the app\'s own failures', () {
    test('400 and 422 become a validation failure with its field errors', () {
      for (final status in [400, 422]) {
        final failure = DioErrorMapper.map(
          _http(
            status,
            body: {
              'success': false,
              'message': 'Validation failed',
              'errors': {
                'amountMinor': ['Amount must be a whole number of paise.'],
              },
            },
          ),
        );

        expect(failure, isA<ValidationFailure>(), reason: 'HTTP $status');
        expect((failure as ValidationFailure).errorsFor('amountMinor'), [
          'Amount must be a whole number of paise.',
        ]);
      }
    });

    test(
      'a validation body the app cannot read is still a validation failure',
      () {
        final failure = DioErrorMapper.map(_http(422, body: 'not json at all'));

        expect(failure, isA<ValidationFailure>());
        expect((failure as ValidationFailure).fieldErrors, isEmpty);
      },
    );

    test('401 is an expired session', () {
      expect(DioErrorMapper.map(_http(401)), isA<UnauthorizedFailure>());
    });

    test('403 is a permission problem, worded differently from a 401', () {
      final failure = DioErrorMapper.map(_http(403));

      expect(failure, isA<UnauthorizedFailure>());
      expect(failure.userMessage, contains('permission'));
      expect(
        failure.userMessage,
        isNot(const UnauthorizedFailure().userMessage),
      );
    });

    test(
      '403 with code email_not_verified is its own case for the login screen',
      () {
        final failure = DioErrorMapper.map(
          _http(
            403,
            body: {
              'success': false,
              'code': 'email_not_verified',
              'data': {'email': 'someone@example.com'},
            },
          ),
        );

        expect(failure, isA<EmailNotVerifiedFailure>());
        expect(
          (failure as EmailNotVerifiedFailure).email,
          'someone@example.com',
        );
      },
    );

    test('404, 409 and 429 each get their own type', () {
      expect(DioErrorMapper.map(_http(404)), isA<NotFoundFailure>());
      expect(DioErrorMapper.map(_http(409)), isA<ConflictFailure>());
      expect(DioErrorMapper.map(_http(429)), isA<RateLimitedFailure>());
    });

    test('every 5xx is a server failure', () {
      for (final status in [500, 502, 503, 504]) {
        expect(
          DioErrorMapper.map(_http(status)),
          isA<ServerFailure>(),
          reason: 'HTTP $status',
        );
      }
    });

    test('a status outside the contract is unknown, not guessed at', () {
      expect(DioErrorMapper.map(_http(418)), isA<UnknownFailure>());
    });
  });

  group('transport errors', () {
    test('every timeout stage becomes a timeout failure', () {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        expect(
          DioErrorMapper.map(_transport(type)),
          isA<TimeoutFailure>(),
          reason: '$type',
        );
      }
    });

    test('no connection is a network failure', () {
      expect(
        DioErrorMapper.map(_transport(DioExceptionType.connectionError)),
        isA<NetworkFailure>(),
      );
      expect(
        DioErrorMapper.map(
          _transport(
            DioExceptionType.unknown,
            error: const SocketException('no route to host'),
          ),
        ),
        isA<NetworkFailure>(),
      );
    });

    test('a bad certificate is not treated as a passing network blip', () {
      final failure = DioErrorMapper.map(
        _transport(DioExceptionType.badCertificate),
      );

      expect(failure, isA<NetworkFailure>());
      expect(failure.debugDetail, contains('bad certificate'));
    });

    test('a cancelled request is its own failure, not an error to show', () {
      expect(
        DioErrorMapper.map(_transport(DioExceptionType.cancel)),
        isA<RequestCancelledFailure>(),
      );
    });

    test('plain Dart errors still map', () {
      expect(
        DioErrorMapper.map(TimeoutException('too slow')),
        isA<TimeoutFailure>(),
      );
      expect(
        DioErrorMapper.map(const SocketException('offline')),
        isA<NetworkFailure>(),
      );
      // Unreadable JSON means the call worked and the answer did not.
      expect(
        DioErrorMapper.map(const FormatException('unexpected <')),
        isA<ServerFailure>(),
      );
      expect(DioErrorMapper.map(Object()), isA<UnknownFailure>());
    });

    test('a Failure thrown inside the data layer passes through untouched', () {
      const original = ConflictFailure(debugDetail: 'duplicate id');
      expect(identical(DioErrorMapper.map(original), original), isTrue);
    });
  });

  group('server text never reaches the user', () {
    test("the server's message goes to the log, not the screen", () {
      final failure = DioErrorMapper.map(
        _http(
          500,
          body: {
            'success': false,
            'message':
                'duplicate key value violates unique constraint '
                '"transactions_pkey"',
          },
        ),
      );

      expect(failure.userMessage, isNot(contains('constraint')));
      expect(failure.userMessage, isNot(contains('transactions_pkey')));
      expect(failure.debugDetail, contains('transactions_pkey'));
    });

    test('the log line says which call failed and how', () {
      final failure = DioErrorMapper.map(
        _http(404, path: '/transactions/tx-9', method: 'DELETE'),
      );

      expect(failure.debugDetail, contains('DELETE'));
      expect(failure.debugDetail, contains('/transactions/tx-9'));
      expect(failure.debugDetail, contains('404'));
    });
  });

  group('guard', () {
    test('wraps a value in Ok', () async {
      final result = await DioErrorMapper.guard(() async => 42);
      expect(result, const Ok(42));
    });

    test('wraps a throw in Err, mapped', () async {
      final result = await DioErrorMapper.guard<int>(
        () async => throw _http(409),
      );

      expect(result, isA<Err<int>>());
      expect((result as Err<int>).failure, isA<ConflictFailure>());
    });

    test('a call that never answers times out rather than hanging', () async {
      final result = await DioErrorMapper.guard<int>(
        () => Completer<int>().future,
        timeout: const Duration(milliseconds: 20),
      );

      expect(result, isA<Err<int>>());
      expect((result as Err<int>).failure, isA<TimeoutFailure>());
    });
  });
}
