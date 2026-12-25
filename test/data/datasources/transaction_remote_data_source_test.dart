import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/network/api_client.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/data/datasources/transaction_remote_data_source.dart';
import 'package:penny/data/repositories/api_transaction_repository.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';

/// What the fake server was asked, so a test can assert on the request as
/// well as on what came back.
class _Call {
  _Call(this.method, this.path, this.query, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> query;
  final Object? body;
}

/// A transport that answers from a script.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);

  final ({int status, Object? body}) Function(RequestOptions options) reply;
  final List<_Call> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(
      _Call(options.method, options.path, options.queryParameters, options.data),
    );
    final answer = reply(options);
    return ResponseBody.fromString(
      jsonEncode(answer.body),
      answer.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adapter adapter;
  late TransactionRepository repository;

  /// Wires the repository to a server that answers [reply].
  void serve(({int status, Object? body}) Function(RequestOptions o) reply) {
    adapter = _Adapter(reply);
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://api.test/api/v1',
        validateStatus: (status) => status != null && status < 400,
      ),
    )..httpClientAdapter = adapter;

    repository = ApiTransactionRepository(
      TransactionRemoteDataSource(ApiClient(dio: dio)),
    );
  }

  ({int status, Object? body}) ok(Object? data) => (
    status: 200,
    body: {'success': true, 'message': null, 'data': data, 'errors': null},
  );

  Map<String, Object?> row({
    String id = 'a1',
    int amountMinor = 125050,
    String source = 'manual',
    bool isIncome = false,
    String dateTime = '2026-12-24T09:30:00.000Z',
  }) => {
    'id': id,
    'merchant': 'Imtiaz',
    'category': 'Grocery',
    'amountMinor': amountMinor,
    'dateTime': dateTime,
    'paymentMethod': 'Card',
    'source': source,
    'isIncome': isIncome,
    'receiptId': null,
    'smsRecordId': null,
    'voiceRecordId': null,
  };

  group('reading a page', () {
    test('the whole filter is sent to the server, not applied here', () async {
      serve((_) => ok({'items': [], 'nextCursor': null}));

      await repository.getTransactionPage(
        PageRequest(cursor: 'opaque-cursor', limit: 20),
        filter: TransactionFilter(
          search: '  milk  ',
          category: 'Grocery',
          source: TransactionSource.sms,
          from: DateTime.utc(2026, 12, 1),
          to: DateTime.utc(2026, 12, 31),
        ),
      );

      final call = adapter.calls.single;
      expect(call.method, 'GET');
      expect(call.path, '/transactions');
      expect(call.query, {
        'cursor': 'opaque-cursor',
        'limit': 20,
        // Trimmed, because a stray space would be a substring the server
        // matches on and no row would contain it.
        'search': 'milk',
        'category': 'Grocery',
        // The enum's own name, never 'TransactionSource.sms'.
        'source': 'sms',
        'from': '2026-12-01T00:00:00.000Z',
        'to': '2026-12-31T00:00:00.000Z',
      });
    });

    test('an unset filter sends no empty parameters', () async {
      serve((_) => ok({'items': [], 'nextCursor': null}));

      await repository.getTransactionPage(PageRequest());

      // Not `?category=null`: the server would read that as the literal
      // string and match nothing.
      expect(adapter.calls.single.query, {'limit': 20});
    });

    test('a null nextCursor is the last page, a value is not', () async {
      serve((_) => ok({'items': [row()], 'nextCursor': null}));
      var result = await repository.getTransactionPage(PageRequest());
      expect(_value(result).hasNextPage, isFalse);

      serve((_) => ok({'items': [row()], 'nextCursor': 'more'}));
      result = await repository.getTransactionPage(PageRequest());
      expect(_value(result).hasNextPage, isTrue);
      expect(_value(result).nextCursor, 'more');
    });

    test('an empty page with rows behind it keeps paging', () async {
      // A filtered page can legitimately come back empty while more rows
      // match further down (BACKEND_CONTRACT.md §1.3).
      serve((_) => ok({'items': [], 'nextCursor': 'more'}));

      final result = await repository.getTransactionPage(PageRequest());

      expect(_value(result).items, isEmpty);
      expect(_value(result).hasNextPage, isTrue);
    });

    test('an amount arrives as whole paise and is not rounded', () async {
      serve((_) => ok({'items': [row(amountMinor: 125050)], 'nextCursor': null}));

      final result = await repository.getTransactionPage(PageRequest());

      expect(_value(result).items.single.amountMinor, 125050);
    });

    test('the date comes back as UTC whatever the device is set to', () async {
      serve(
        (_) => ok({
          'items': [row(dateTime: '2026-12-24T09:30:00.000Z')],
          'nextCursor': null,
        }),
      );

      final result = await repository.getTransactionPage(PageRequest());
      final parsed = _value(result).items.single.dateTime;

      expect(parsed.isUtc, isTrue);
      expect(parsed, DateTime.utc(2026, 12, 24, 9, 30));
    });

    test('a source the app does not know fails the read, not silently '
        'becomes manual', () async {
      serve(
        (_) => ok({
          'items': [row(source: 'telepathy')],
          'nextCursor': null,
        }),
      );

      final result = await repository.getTransactionPage(PageRequest());

      // Relabelling it would put a wrong fact on screen with nothing to show
      // it was a guess.
      expect(result, isA<Err<PageResult<TransactionEntity>>>());
      expect(_failure(result), isA<ServerFailure>());
    });

    test('a page payload of the wrong shape is a ServerFailure', () async {
      serve((_) => ok({'items': 'not a list'}));

      final result = await repository.getTransactionPage(PageRequest());

      expect(_failure(result), isA<ServerFailure>());
    });
  });

  group('writing', () {
    test('the app\'s own id is sent and the budget impact is not', () async {
      serve((_) => ok(null));

      await repository.addTransaction(
        TransactionEntity.manualExpense(
          id: 'client-generated-uuid',
          merchant: 'Imtiaz',
          category: 'Grocery',
          amountMinor: 125050,
          dateTime: DateTime.utc(2026, 12, 24, 9, 30),
          paymentMethod: 'Card',
        ),
      );

      final call = adapter.calls.single;
      final body = call.body as Map<String, dynamic>;

      expect(call.method, 'POST');
      expect(call.path, '/transactions');
      // The client generates the id, because an entry can be made offline.
      expect(body['id'], 'client-generated-uuid');
      expect(body['amountMinor'], 125050);
      expect(body['dateTime'], '2026-12-24T09:30:00.000Z');
      expect(body['source'], 'manual');
      // The server computes the budget impact from isIncome and amountMinor;
      // it must not trust a client-sent figure.
      expect(body.containsKey('budgetImpactMinor'), isFalse);
    });

    test('a local time is converted to UTC before it is sent', () async {
      serve((_) => ok(null));

      await repository.addTransaction(
        TransactionEntity.manualIncome(
          id: 'b2',
          merchant: 'Salary',
          category: 'Income',
          amountMinor: 5000000,
          dateTime: DateTime(2026, 12, 24, 9, 30),
          paymentMethod: 'Bank',
        ),
      );

      final sent = (adapter.calls.single.body as Map)['dateTime'] as String;
      expect(sent, endsWith('Z'));
      expect(DateTime.parse(sent), DateTime(2026, 12, 24, 9, 30).toUtc());
    });

    test('deleting sends only the id, never the caller\'s figures', () async {
      serve((_) => ok(null));

      await repository.deleteTransaction(
        transactionId: 'a1',
        category: 'Grocery',
        budgetImpactMinor: 125050,
      );

      final call = adapter.calls.single;
      expect(call.method, 'DELETE');
      expect(call.path, '/transactions/a1');
      // The server derives the category and the impact from the stored row.
      expect(call.body, isNull);
    });
  });

  group('totals', () {
    test('a window\'s totals are read as integers', () async {
      serve(
        (_) => ok({
          'incomeMinor': 12500000,
          'expenseMinor': 8340050,
          'byCategoryMinor': {'food': 2100000, 'transport': 830000},
          'count': 142,
        }),
      );

      final result = await repository.getTotalsBetween(
        from: DateTime.utc(2026, 12),
        to: DateTime.utc(2026, 12, 31),
      );
      final totals = _value(result);

      expect(totals.incomeMinor, 12500000);
      expect(totals.expenseMinor, 8340050);
      expect(totals.byCategoryMinor['food'], 2100000);
      expect(totals.balanceMinor, 12500000 - 8340050);
      expect(totals.count, 142);
    });

    test('an empty window is zero, not an error', () async {
      serve((_) => ok(<String, Object?>{}));

      final result = await repository.getTotalsBetween(
        from: DateTime.utc(2026, 12),
        to: DateTime.utc(2026, 12, 31),
      );

      expect(_value(result).incomeMinor, 0);
      expect(_value(result).byCategoryMinor, isEmpty);
    });
  });

  group('errors never reach the caller as exceptions', () {
    test('every status maps to its own Failure', () async {
      Future<Failure> failureFor(int status) async {
        serve(
          (_) => (
            status: status,
            body: {'success': false, 'message': 'internal detail', 'data': null},
          ),
        );
        return _failure(await repository.getTransactionPage(PageRequest()));
      }

      expect(await failureFor(401), isA<UnauthorizedFailure>());
      expect(await failureFor(404), isA<NotFoundFailure>());
      expect(await failureFor(409), isA<ConflictFailure>());
      expect(await failureFor(422), isA<ValidationFailure>());
      expect(await failureFor(429), isA<RateLimitedFailure>());
      expect(await failureFor(500), isA<ServerFailure>());
    });

    test('the server\'s own wording is logged, never shown', () async {
      serve(
        (_) => (
          status: 500,
          body: {
            'success': false,
            'message': 'relation "transactions" does not exist',
            'data': null,
          },
        ),
      );

      final failure = _failure(
        await repository.getTransactionPage(PageRequest()),
      );

      expect(failure.debugDetail, contains('relation "transactions"'));
      expect(failure.userMessage, isNot(contains('relation')));
    });

    test('a 422 carries its field errors to the form', () async {
      serve(
        (_) => (
          status: 422,
          body: {
            'success': false,
            'message': 'Validation failed',
            'data': null,
            'errors': {
              'amountMinor': ['Amount must be a whole number of paise.'],
            },
          },
        ),
      );

      final failure = _failure(
        await repository.addTransaction(
          TransactionEntity.manualExpense(
            id: 'a1',
            merchant: 'Imtiaz',
            category: 'Grocery',
            amountMinor: 1,
            dateTime: DateTime.utc(2026, 12, 24),
            paymentMethod: 'Card',
          ),
        ),
      );

      expect(
        (failure as ValidationFailure).errorsFor('amountMinor'),
        ['Amount must be a whole number of paise.'],
      );
    });

    test('a dropped connection is a NetworkFailure, not a crash', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = _ThrowingAdapter();
      repository = ApiTransactionRepository(
        TransactionRemoteDataSource(ApiClient(dio: dio)),
      );

      final result = await repository.getRecentTransactions();

      expect(_failure(result), isA<NetworkFailure>());
    });
  });
}

/// A transport with no server behind it at all.
class _ThrowingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException.connectionError(
      requestOptions: options,
      reason: 'network is unreachable',
    );
  }

  @override
  void close({bool force = false}) {}
}

T _value<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => throw StateError('expected Ok, got $failure'),
};

Failure _failure(Result<Object?> result) => switch (result) {
  Ok(:final value) => throw StateError('expected Err, got $value'),
  Err(:final failure) => failure,
};
