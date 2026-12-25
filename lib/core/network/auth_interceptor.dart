import 'dart:async';

import 'package:dio/dio.dart';

import '../utils/app_logger.dart';
import 'token_store.dart';

/// Attaches the session to every request, and handles a 401 once.
///
/// The token is added here and nowhere else, so no endpoint can forget it
/// and none can leak it into a log by building its own header
/// (CLAUDE.md §4).
///
/// On a 401 the interceptor tries `POST /auth/refresh` exactly once and
/// replays the original request with the new token. If the refresh is
/// refused, the session is cleared and [onSessionExpired] fires — one
/// sign-out, decided in one place, however many requests were in flight.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required TokenStore tokens,
    required Dio refreshClient,
    required Future<void> Function() onSessionExpired,
  }) : _tokens = tokens,
       _refreshClient = refreshClient,
       _onSessionExpired = onSessionExpired;

  final TokenStore _tokens;

  /// A second Dio with no interceptors, used only for `/auth/refresh`.
  ///
  /// Refreshing through the main client would re-enter this interceptor: a
  /// 401 from the refresh call would try to refresh, which would 401, for as
  /// long as the stack held out.
  final Dio _refreshClient;

  final Future<void> Function() _onSessionExpired;

  /// The refresh in progress, if any.
  ///
  /// Several requests fail with a 401 at the same moment — the dashboard
  /// alone fires four. They all await this one future, so the refresh token
  /// is spent once. Rotating it twice would make the server treat the second
  /// use as a stolen token and revoke the whole session, which is correct of
  /// it and fatal for us.
  Future<bool>? _refreshing;

  /// Paths that must never carry a token or trigger a refresh: a failed
  /// login is a wrong password, not an expired session.
  static const _publicPaths = {
    '/auth/login',
    '/auth/signup',
    '/auth/refresh',
    '/auth/password-reset',
    '/auth/resend-verification',
  };

  static bool _isPublic(String path) =>
      _publicPaths.any((p) => path.endsWith(p));

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _tokens.accessToken;
    if (token != null && !_isPublic(options.path)) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;

    final isAuthError = err.response?.statusCode == 401;
    final alreadyRetried = options.extra[_retriedKey] == true;

    if (!isAuthError || alreadyRetried || _isPublic(options.path)) {
      handler.next(err);
      return;
    }

    final refreshed = await _refreshOnce();
    if (!refreshed) {
      handler.next(err);
      return;
    }

    try {
      // Same request, new token, marked so a second 401 gives up instead of
      // refreshing again.
      options.extra[_retriedKey] = true;
      options.headers['Authorization'] = 'Bearer ${_tokens.accessToken}';
      final response = await _refreshClient.fetch<Object?>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  static const _retriedKey = 'fynx.retried_after_refresh';

  /// Runs the refresh, or joins the one already running.
  Future<bool> _refreshOnce() {
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight;

    final attempt = _refresh();
    _refreshing = attempt;
    // Cleared whichever way it goes, so the next 401 after a successful
    // refresh can refresh again when that token expires too.
    attempt.whenComplete(() => _refreshing = null);
    return attempt;
  }

  Future<bool> _refresh() async {
    final refreshToken = await _tokens.readRefreshToken();
    if (refreshToken == null) {
      await _expire('no refresh token stored');
      return false;
    }

    try {
      final response = await _refreshClient.post<Object?>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );

      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final access = data is Map ? data['accessToken'] : null;
      final refresh = data is Map ? data['refreshToken'] : null;

      if (access is! String || refresh is! String) {
        await _expire('refresh response had no token pair');
        return false;
      }

      await _tokens.save(accessToken: access, refreshToken: refresh);
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null && status >= 400 && status < 500) {
        // The server answered and said no: the refresh token is spent,
        // revoked or forged. There is nothing left to try.
        await _expire('refresh refused with HTTP $status');
        return false;
      }
      // No answer at all — a dead connection, a timeout, a 502 from a
      // restarting server. The token may well still be good, so the session
      // stays and the original request fails with its own error. Signing
      // somebody out because their train went into a tunnel would be a bug.
      AppLogger.debug('auth', 'refresh could not reach the server: ${e.type}');
      return false;
    }
  }

  /// Clears the session and tells the app once.
  ///
  /// The token is dropped before the callback runs, so whatever the app does
  /// next — redraw, navigate, retry — cannot pick the dead token back up.
  Future<void> _expire(String reason) async {
    AppLogger.debug('auth', 'session expired: $reason');
    await _tokens.clear();
    await _onSessionExpired();
  }
}
