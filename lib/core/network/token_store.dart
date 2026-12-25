import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The three operations a token store needs from secure storage.
///
/// A port rather than a direct dependency on `FlutterSecureStorage`, for one
/// reason worth the extra file: this is the app's most security-sensitive
/// code, and the refresh-once behaviour in `AuthInterceptor` has to be
/// testable without a platform channel. Testing it against the plugin's own
/// class means a fake that re-declares seven optional per-platform options
/// arguments and breaks whenever the plugin renames one.
abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// The real store: the Keychain on iOS, the Keystore on Android.
class PlatformSecureStore implements SecureKeyValueStore {
  const PlatformSecureStore([
    this._storage = const FlutterSecureStorage(
      // first_unlock, not first_unlock_this_device: the token should survive
      // a device restore, and it is useless without the account's password.
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock,
      ),
    ),
  ]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Where the session lives.
///
/// Never `SharedPreferences`, never a plain file, never a log line
/// (CLAUDE.md never-ignore rule 8). A rooted device can read
/// `SharedPreferences` as a world-readable XML file; the platform keystores
/// are the only storage on a phone worth calling secure.
///
/// Two tokens, because they have different lifetimes and different jobs: the
/// access token is short-lived and sent with every request; the refresh token
/// is long-lived, sent only to `/auth/refresh`, and rotated on each use.
class TokenStore {
  TokenStore({SecureKeyValueStore? storage})
    : _storage = storage ?? const PlatformSecureStore();

  final SecureKeyValueStore _storage;

  static const _accessKey = 'fynx.auth.access_token';
  static const _refreshKey = 'fynx.auth.refresh_token';

  /// Kept in memory as well as on disk, because the auth interceptor reads it
  /// on every single request and a platform-channel round trip per request is
  /// a cost the UI thread does not need to pay.
  String? _cachedAccess;

  /// Reads the stored session into memory. Call once at startup.
  Future<void> load() async {
    _cachedAccess = await _storage.read(_accessKey);
  }

  /// The current access token, or null when nobody is signed in.
  String? get accessToken => _cachedAccess;

  Future<String?> readRefreshToken() => _storage.read(_refreshKey);

  /// Stores a freshly issued pair.
  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {
    _cachedAccess = accessToken;
    await _storage.write(_accessKey, accessToken);
    await _storage.write(_refreshKey, refreshToken);
  }

  /// Forgets the session: on sign-out, and when a refresh is refused.
  ///
  /// Clearing both the cache and the disk matters — a stale in-memory token
  /// would keep being attached to requests that can only ever get a 401
  /// (CLAUDE.md §4: clear tokens and cached personal data on logout).
  Future<void> clear() async {
    _cachedAccess = null;
    await _storage.delete(_accessKey);
    await _storage.delete(_refreshKey);
  }

  /// Whether there is a session to attach to a request.
  bool get hasSession => _cachedAccess != null;
}
