import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/network/auth_interceptor.dart';
import 'package:penny/core/network/token_store.dart';

/// Storage that lives in a map, so the test needs no platform channel.
class _MemoryStore implements SecureKeyValueStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// One scripted reply.
typedef _Reply = ({int status, Object? body});

/// A transport that answers from a script and records what it was asked.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.reply);

  /// Decides the reply for a request. Also the place a test can block.
  final Future<_Reply> Function(RequestOptions options) reply;

  final List<RequestOptions> calls = [];

  /// The Authorization header as it was *at the moment of the call*. Dio
  /// replays a refreshed request by passing the same `RequestOptions` back,
  /// with its headers map rewritten in place, so the header has to be copied
  /// here or the first attempt appears to have carried the second token.
  final List<String?> auth = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    auth.add(options.headers['Authorization'] as String?);
    final answer = await reply(options);
    return ResponseBody.fromString(
      jsonEncode(answer.body ?? {'success': true, 'data': null}),
      answer.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Headers the interceptor added, per call, in order.
List<String?> _authHeaders(_ScriptedAdapter adapter) => adapter.auth;

void main() {
  late TokenStore tokens;
  late _MemoryStore storage;

  setUp(() async {
    storage = _MemoryStore();
    tokens = TokenStore(storage: storage);
    await tokens.save(accessToken: 'access-1', refreshToken: 'refresh-1');
  });

  /// Builds a client whose transport follows [reply], with the interceptor
  /// under test installed.
  ({Dio dio, _ScriptedAdapter adapter, List<String> expiries}) build(
    Future<_Reply> Function(RequestOptions options) reply,
  ) {
    final options = BaseOptions(
      baseUrl: 'https://api.test/api/v1',
      validateStatus: (status) => status != null && status < 400,
    );
    final adapter = _ScriptedAdapter(reply);

    final dio = Dio(options)..httpClientAdapter = adapter;
    final refreshClient = Dio(options)..httpClientAdapter = adapter;

    final expiries = <String>[];
    dio.interceptors.add(
      AuthInterceptor(
        tokens: tokens,
        refreshClient: refreshClient,
        onSessionExpired: () async => expiries.add('signed out'),
      ),
    );

    return (dio: dio, adapter: adapter, expiries: expiries);
  }

  _Reply ok([Object? data]) =>
      (status: 200, body: {'success': true, 'data': data, 'errors': null});

  const unauthorized = (
    status: 401,
    body: {'success': false, 'message': 'Token expired', 'errors': null},
  );

  _Reply refreshed(String access, String refresh) =>
      ok({'accessToken': access, 'refreshToken': refresh});

  test(
    'attaches the stored access token to an authenticated request',
    () async {
      final client = build((_) async => ok());

      await client.dio.get<Object?>('/transactions');

      expect(_authHeaders(client.adapter), ['Bearer access-1']);
    },
  );

  test('sends no token on the public auth routes', () async {
    final client = build((_) async => ok());

    await client.dio.post<Object?>('/auth/login', data: {});
    await client.dio.post<Object?>('/auth/password-reset', data: {});

    expect(_authHeaders(client.adapter), [null, null]);
  });

  test('sends no token when nobody is signed in', () async {
    await tokens.clear();
    final client = build((_) async => ok());

    await client.dio.get<Object?>('/transactions');

    expect(_authHeaders(client.adapter), [null]);
  });

  test(
    'a 401 refreshes once and replays the request with the new token',
    () async {
      var served = 0;
      final client = build((options) async {
        if (options.path.endsWith('/auth/refresh')) {
          return refreshed('access-2', 'refresh-2');
        }
        served++;
        return served == 1 ? unauthorized : ok({'id': 'tx-1'});
      });

      final response = await client.dio.get<Object?>('/transactions');

      expect((response.data! as Map)['data'], {'id': 'tx-1'});
      // original (stale) → refresh → replay (fresh)
      expect(_authHeaders(client.adapter), [
        'Bearer access-1',
        null,
        'Bearer access-2',
      ]);
      expect(client.expiries, isEmpty);
    },
  );

  test('the rotated pair is what gets stored', () async {
    final seen = <String>{};
    final client = build((options) async {
      if (options.path.endsWith('/auth/refresh')) {
        return refreshed('access-2', 'refresh-2');
      }
      // First attempt 401s, the replay succeeds.
      return seen.add(options.path) ? unauthorized : ok();
    });

    await client.dio.get<Object?>('/transactions');

    expect(tokens.accessToken, 'access-2');
    expect(await tokens.readRefreshToken(), 'refresh-2');
  });

  test('a second 401 after the refresh gives up instead of looping', () async {
    var refreshes = 0;
    final client = build((options) async {
      if (options.path.endsWith('/auth/refresh')) {
        refreshes++;
        return refreshed('access-2', 'refresh-2');
      }
      return unauthorized;
    });

    await expectLater(
      client.dio.get<Object?>('/transactions'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );

    expect(refreshes, 1, reason: 'the retry must not refresh again');
  });

  test('four requests failing at once share one refresh', () async {
    // The dashboard fires four. Spending the refresh token four times would
    // look like a stolen token to the server and revoke the whole session.
    var refreshes = 0;
    final seen = <String>{};
    final client = build((options) async {
      if (options.path.endsWith('/auth/refresh')) {
        refreshes++;
        // Slow enough that all four 401s are in flight first.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return refreshed('access-2', 'refresh-2');
      }
      // Each path fails once, then succeeds.
      if (seen.add(options.path)) return unauthorized;
      return ok();
    });

    await Future.wait([
      client.dio.get<Object?>('/transactions'),
      client.dio.get<Object?>('/budgets'),
      client.dio.get<Object?>('/vaults'),
      client.dio.get<Object?>('/categories'),
    ]);

    expect(refreshes, 1);
  });

  test('a refused refresh clears the session and signs out once', () async {
    final client = build((options) async {
      if (options.path.endsWith('/auth/refresh')) return unauthorized;
      return unauthorized;
    });

    await expectLater(
      client.dio.get<Object?>('/transactions'),
      throwsA(isA<DioException>()),
    );

    expect(tokens.accessToken, isNull);
    expect(await tokens.readRefreshToken(), isNull);
    expect(storage.values, isEmpty, reason: 'nothing may survive on disk');
    expect(client.expiries, ['signed out']);
  });

  test('a refresh that never reaches the server keeps the session', () async {
    final client = build((options) async {
      if (options.path.endsWith('/auth/refresh')) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'network is unreachable',
        );
      }
      return unauthorized;
    });

    await expectLater(
      client.dio.get<Object?>('/transactions'),
      throwsA(isA<DioException>()),
    );

    // The token was never refused, only unreachable. Dropping it here would
    // sign somebody out for going through a tunnel.
    expect(tokens.accessToken, 'access-1');
    expect(await tokens.readRefreshToken(), 'refresh-1');
    expect(client.expiries, isEmpty);
  });

  test(
    'a refresh response with no token pair is treated as a refusal',
    () async {
      final client = build((options) async {
        if (options.path.endsWith('/auth/refresh')) {
          return ok({'accessToken': 'access-2'}); // no refreshToken
        }
        return unauthorized;
      });

      await expectLater(
        client.dio.get<Object?>('/transactions'),
        throwsA(isA<DioException>()),
      );

      expect(tokens.accessToken, isNull);
      expect(client.expiries, ['signed out']);
    },
  );

  test(
    'a 401 from the login route is a wrong password, not an expiry',
    () async {
      var refreshes = 0;
      final client = build((options) async {
        if (options.path.endsWith('/auth/refresh')) {
          refreshes++;
          return refreshed('access-2', 'refresh-2');
        }
        return unauthorized;
      });

      await expectLater(
        client.dio.post<Object?>('/auth/login', data: {}),
        throwsA(isA<DioException>()),
      );

      expect(refreshes, 0);
      expect(tokens.accessToken, 'access-1', reason: 'session untouched');
      expect(client.expiries, isEmpty);
    },
  );

  test('a non-401 error is passed along without refreshing', () async {
    var refreshes = 0;
    final client = build((options) async {
      if (options.path.endsWith('/auth/refresh')) {
        refreshes++;
        return refreshed('access-2', 'refresh-2');
      }
      return (status: 500, body: {'success': false, 'message': 'boom'});
    });

    await expectLater(
      client.dio.get<Object?>('/transactions'),
      throwsA(isA<DioException>()),
    );

    expect(refreshes, 0);
  });
}

/// True the first time it is asked about a given non-refresh path.
