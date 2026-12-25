import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../error/failures.dart';
import '../utils/app_logger.dart';
import 'api_config.dart';
import 'api_response.dart';
import 'auth_interceptor.dart';
import 'token_store.dart';

/// The app's one HTTP client.
///
/// Data sources take this, not a `Dio`, so that the envelope in
/// [ApiResponse] is unwrapped in one place and every call comes back as the
/// payload type the caller asked for — never a `Map<String, dynamic>`
/// (audit M7, CLAUDE.md never-ignore rule 10).
///
/// Errors are left to throw: every repository method already runs inside
/// `DioErrorMapper.guard`, which turns a `DioException` into the right
/// [Failure]. Catching here would mean deciding twice.
class ApiClient {
  ApiClient({required Dio dio}) : _dio = dio;

  /// Builds the configured client, including its auth interceptor.
  ///
  /// [onSessionExpired] runs when a refresh is refused — the app signs out.
  factory ApiClient.create({
    required TokenStore tokens,
    required Future<void> Function() onSessionExpired,
    String? baseUrl,
  }) {
    final options = BaseOptions(
      baseUrl: baseUrl ?? ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      sendTimeout: ApiConfig.sendTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
      // The app reads the status code itself, through DioErrorMapper, for
      // every code the contract defines. dio still throws; this just keeps
      // the response body attached to the exception so the field errors in
      // a 422 survive.
      validateStatus: (status) => status != null && status < 400,
    );

    final dio = Dio(options);
    // No interceptors: refreshing through the main client would re-enter the
    // interceptor that asked for the refresh.
    final refreshClient = Dio(options);

    dio.interceptors.add(
      AuthInterceptor(
        tokens: tokens,
        refreshClient: refreshClient,
        onSessionExpired: onSessionExpired,
      ),
    );

    return ApiClient(dio: dio);
  }

  final Dio _dio;

  /// The underlying client, for the few callers that need it: a multipart
  /// upload, or a test that installs its own adapter.
  Dio get raw => _dio;

  /// GET, returning the envelope's `data` read through [fromData].
  Future<T> get<T>(
    String path, {
    Map<String, Object?>? query,
    required T Function(Object? data) fromData,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<Object?>(
      path,
      queryParameters: _clean(query),
      cancelToken: cancelToken,
    );
    return _unwrap(response, fromData, path);
  }

  /// GET for a response that is a file rather than the envelope.
  ///
  /// The only such routes are the receipt photos, which are served as image
  /// bytes with `@RawResponse()` on the server: there is nowhere in a JPEG
  /// to put `success` and `errors`. Everything else goes through [get] and
  /// `ApiResponse<T>` (CLAUDE.md §10).
  Future<Uint8List> getBytes(
    String path, {
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
      cancelToken: cancelToken,
    );

    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw ServerFailure(debugDetail: '$path returned no bytes');
    }

    return Uint8List.fromList(bytes);
  }

  Future<T> post<T>(
    String path, {
    Object? body,
    Map<String, Object?>? query,
    required T Function(Object? data) fromData,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.post<Object?>(
      path,
      data: body,
      queryParameters: _clean(query),
      cancelToken: cancelToken,
    );
    return _unwrap(response, fromData, path);
  }

  Future<T> patch<T>(
    String path, {
    Object? body,
    required T Function(Object? data) fromData,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.patch<Object?>(
      path,
      data: body,
      cancelToken: cancelToken,
    );
    return _unwrap(response, fromData, path);
  }

  Future<T> delete<T>(
    String path, {
    Object? body,
    required T Function(Object? data) fromData,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.delete<Object?>(
      path,
      data: body,
      cancelToken: cancelToken,
    );
    return _unwrap(response, fromData, path);
  }

  /// A call whose response body carries nothing worth reading.
  ///
  /// Still parses the envelope, because `success: false` with a 200 would
  /// otherwise pass silently — the contract forbids it, and this is what
  /// notices if it happens anyway.
  Future<void> send(
    String path, {
    String method = 'POST',
    Object? body,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.request<Object?>(
      path,
      data: body,
      options: Options(method: method),
      cancelToken: cancelToken,
    );
    _unwrap<void>(response, (_) {}, path);
  }

  T _unwrap<T>(
    Response<Object?> response,
    T Function(Object? data) fromData,
    String path,
  ) {
    final parsed = ApiResponse.parse<T>(response.data, fromData);

    if (!parsed.success) {
      // A 2xx that says it failed. The contract rules this out, so it is a
      // server bug rather than a case to handle gracefully — but failing
      // loudly beats showing a screen built from a failed response.
      AppLogger.error(
        'api',
        'HTTP ${response.statusCode} on $path said success: false',
      );
      throw ServerFailure(debugDetail: '$path: ${parsed.message}');
    }

    return parsed.data as T;
  }

  /// Drops absent query parameters so an unset filter is not sent as
  /// `?category=null`, which the server would read as the literal string.
  static Map<String, Object?>? _clean(Map<String, Object?>? query) {
    if (query == null) return null;
    final out = <String, Object?>{};
    query.forEach((key, value) {
      if (value != null) out[key] = value;
    });
    return out.isEmpty ? null : out;
  }
}
