import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:penny/core/network/api_client.dart';

/// One request the fake server was asked to answer.
class ApiCall {
  ApiCall(this.method, this.path, this.query, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> query;
  final Object? body;

  /// The decoded JSON body, for a request that sent one.
  Map<String, dynamic> get json => body as Map<String, dynamic>;
}

/// A reply the script can give.
typedef ApiReply = ({int status, Object? body});

/// A fake API, shared by the data-source tests so each one scripts answers
/// instead of re-implementing a transport.
///
/// Deliberately a scripted `HttpClientAdapter` rather than a mocked
/// `ApiClient`: the envelope, the status-code mapping and the query string
/// are exactly the parts worth testing, and mocking the client would skip
/// all three.
class FakeApiServer {
  FakeApiServer(this._reply);

  /// Answers from a fixed list of replies, in order — the last one repeats.
  factory FakeApiServer.replying(List<ApiReply> replies) {
    var index = 0;
    return FakeApiServer((_) {
      final reply = replies[index.clamp(0, replies.length - 1)];
      index++;
      return reply;
    });
  }

  final ApiReply Function(RequestOptions options) _reply;

  /// Every request made, in order.
  final List<ApiCall> calls = [];

  ApiCall get lastCall => calls.last;

  /// A client wired to this server.
  ApiClient get client {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://api.test/api/v1',
        validateStatus: (status) => status != null && status < 400,
      ),
    )..httpClientAdapter = _Adapter(this);
    return ApiClient(dio: dio);
  }

  /// A successful envelope around [data].
  static ApiReply ok([Object? data]) => (
    status: 200,
    body: {'success': true, 'message': null, 'data': data, 'errors': null},
  );

  /// A file route's answer: the bytes themselves, with no envelope.
  static ApiReply bytes(List<int> body) => (status: 200, body: body);

  /// A failure the server reports, with its own internal wording.
  static ApiReply fail(
    int status, {
    String message = 'internal detail',
    Map<String, Object?>? errors,
  }) => (
    status: status,
    body: {
      'success': false,
      'message': message,
      'data': null,
      'errors': errors,
    },
  );
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this._server);

  final FakeApiServer _server;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    _server.calls.add(
      ApiCall(
        options.method,
        options.path,
        options.queryParameters,
        options.data,
      ),
    );
    final answer = _server._reply(options);

    // A file route answers with bytes and no envelope — the receipt photos
    // are the only ones — so a reply whose body is already bytes is sent as
    // they are rather than JSON-encoded into an array of numbers.
    if (answer.body case final List<int> bytes) {
      return ResponseBody.fromBytes(
        bytes,
        answer.status,
        headers: {
          Headers.contentTypeHeader: ['image/jpeg'],
        },
      );
    }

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
