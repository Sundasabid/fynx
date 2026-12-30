import 'dart:async';

import '../../core/network/api_client.dart';
import '../../core/network/token_store.dart';
import '../../core/utils/app_logger.dart';
import '../models/user_dto.dart';

/// Auth calls, the token store, and the one stream the app's whole session
/// hangs off.
///
/// Firestore gave `authStateChanges()` for free. Over HTTP the state is
/// "there is a token in the keystore", so this class owns it: sign-in saves
/// the pair and pushes the profile, sign-out clears it and pushes null, and
/// every `/me` write pushes the profile the endpoint returned.
class AuthRemoteDataSource {
  AuthRemoteDataSource({
    required this._client,
    required this._tokens,
    this.onSignedOut,
  });

  final ApiClient _client;
  final TokenStore _tokens;

  /// Run whenever the session ends, by any route: sign-out, "log out of all
  /// devices", or a refresh the server refused.
  ///
  /// It is here rather than in three call sites because [_push] is already
  /// the one place that decides the session is over. What it does is wired
  /// in `di.dart`: cached personal data has to go with the account it
  /// belongs to (CLAUDE.md §4).
  final void Function()? onSignedOut;

  /// Null means signed out. Broadcast, because the router, the settings
  /// screen and the dashboard all watch it.
  final _profiles = StreamController<UserDto?>.broadcast();

  /// The last profile pushed, replayed to a listener that subscribes later —
  /// a screen opened after sign-in must not start out as signed out.
  UserDto? _latest;
  bool _hasEmitted = false;

  Stream<UserDto?> watch() async* {
    if (_hasEmitted) {
      yield _latest;
    } else {
      // First listener decides the session from what is in the keystore.
      yield await restoreSession();
    }
    yield* _profiles.stream;
  }

  /// Reads the stored session at startup, so someone who signed in last week
  /// opens the app signed in.
  ///
  /// A failed `GET /me` here does **not** clear the session: a dead
  /// connection at launch is not a sign-out, and the auth interceptor
  /// already clears the tokens when the server actually refuses them.
  Future<UserDto?> restoreSession() async {
    await _tokens.load();
    if (!_tokens.hasSession) {
      _push(null);
      return null;
    }

    try {
      return _push(await _fetchProfile());
    } catch (error) {
      AppLogger.error('auth', 'could not load the stored session', error);
      // Signed in as far as the token says; the profile will arrive on the
      // next successful read.
      return null;
    }
  }

  /// Creates the account. Returns the new user; no session is issued,
  /// because the address has to be verified before a sign-in succeeds.
  Future<UserDto> signUp({
    required String id,
    required String email,
    required String password,
    required String fullName,
  }) async {
    await _client.send(
      '/auth/signup',
      body: {
        // Client-generated, like every other record the app creates.
        'id': id,
        'email': email,
        'password': password,
        'fullName': fullName,
      },
    );

    // The endpoint deliberately returns no profile, so build the one the
    // caller asked for rather than claiming a session exists.
    return UserDto(id: id, email: email, fullName: fullName);
  }

  /// Signs in and stores the pair.
  Future<UserDto> signIn({
    required String email,
    required String password,
  }) async {
    final pair = await _client.post<({String access, String refresh})>(
      '/auth/login',
      body: {'email': email, 'password': password},
      fromData: _tokenPair,
    );

    await _tokens.save(accessToken: pair.access, refreshToken: pair.refresh);

    // One round trip more than putting the profile in the login response,
    // and one fewer place for the profile's shape to live.
    return _push(await _fetchProfile())!;
  }

  /// Signs out this device.
  ///
  /// The tokens are cleared whatever the server says. A logout that fails
  /// because the network dropped must still log the person out of the phone
  /// in their hand; the refresh token is revoked server-side on its next use
  /// anyway, and leaving a session behind on a shared device is the worse
  /// outcome by a distance.
  Future<void> signOut() async {
    final refreshToken = await _tokens.readRefreshToken();
    try {
      if (refreshToken != null) {
        await _client.send(
          '/auth/logout',
          body: {'refreshToken': refreshToken},
        );
      }
    } catch (error) {
      AppLogger.error('auth', 'logout call failed; clearing anyway', error);
    } finally {
      await _tokens.clear();
      _push(null);
    }
  }

  /// "Log out of all devices".
  Future<void> revokeAllSessions() async {
    await _client.send('/auth/revoke-all');
    await _tokens.clear();
    _push(null);
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _client.send('/auth/password-reset', body: {'email': email});
  }

  Future<void> resendVerificationEmail({
    required String email,
    required String password,
  }) {
    return _client.send(
      '/auth/resend-verification',
      body: {'email': email, 'password': password},
    );
  }

  /// Applies a partial update to `/me` and pushes the profile it returns.
  ///
  /// Only the fields present are written, so the app sends just what changed
  /// (BACKEND_CONTRACT.md §2.1) — sending the whole profile would let a
  /// stale screen quietly overwrite a field someone changed elsewhere.
  Future<UserDto> patch(String path, Map<String, Object?> changes) async {
    final dto = await _client.patch<UserDto>(
      path,
      body: _present(changes),
      fromData: _profile,
    );
    return _push(dto)!;
  }

  /// Awards points for a server-validated challenge action.
  ///
  /// No amount is sent and none would be accepted: the server decides the
  /// value and performs the challenge's state transition in the same
  /// database transaction (audit H9).
  Future<UserDto> awardOnyxPoints({
    required String reason,
    required String challengeId,
  }) async {
    final dto = await _client.post<UserDto>(
      '/me/onyx-points',
      body: {'reason': reason, 'challengeId': challengeId},
      fromData: _profile,
    );
    return _push(dto)!;
  }

  /// Changes the address. The new one has to be confirmed from its own
  /// email, so the profile does not change here and nothing is pushed.
  Future<void> updateEmail({
    required String newEmail,
    required String password,
  }) {
    return _client.send(
      '/me/email',
      method: 'PATCH',
      body: {'newEmail': newEmail, 'password': password},
    );
  }

  /// Tells the app the session is gone.
  ///
  /// Called by the auth interceptor when a refresh is refused — the tokens
  /// are already cleared by then, and this is what moves the UI. It is a
  /// method rather than the interceptor reaching into the stream so that
  /// "signed out" is pushed from exactly one place.
  void markSignedOut() => _push(null);

  /// Closes the stream when the app shuts down (never-ignore rule 12).
  Future<void> dispose() => _profiles.close();

  Future<UserDto> _fetchProfile() =>
      _client.get<UserDto>('/me', fromData: _profile);

  UserDto? _push(UserDto? dto) {
    final wasSignedIn = _latest != null;
    _latest = dto;
    _hasEmitted = true;
    if (!_profiles.isClosed) _profiles.add(dto);
    // Only on the way out, not on the null pushed at launch when there was
    // no stored session.
    if (dto == null && wasSignedIn) onSignedOut?.call();
    return dto;
  }

  static UserDto _profile(Object? data) =>
      UserDto.fromJson(data! as Map<String, dynamic>);

  static ({String access, String refresh}) _tokenPair(Object? data) {
    final map = data as Map<String, dynamic>;
    return (
      access: map['accessToken'] as String,
      refresh: map['refreshToken'] as String,
    );
  }

  /// Drops the arguments the caller left out, so a `null` means "not
  /// changing this" rather than "set this to null".
  static Map<String, Object?> _present(Map<String, Object?> changes) {
    final out = <String, Object?>{};
    changes.forEach((key, value) {
      if (value != null) out[key] = value;
    });
    return out;
  }
}
