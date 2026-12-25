/// Where the API lives, and how long the app waits for it.
///
/// The base URL arrives through `--dart-define`, never as a literal in the
/// source: dev, staging and production point at different hosts, and a URL
/// compiled into the APK is one more thing to rebuild to change
/// (CLAUDE.md §4).
///
/// ```
/// flutter run --dart-define=FYNX_API_BASE_URL=http://10.0.2.2:3000/api/v1
/// ```
///
/// `10.0.2.2` is the host machine as seen from the Android emulator; a real
/// device on the same network needs the machine's LAN address.
abstract final class ApiConfig {
  /// The API root, including the version segment: `https://host/api/v1`.
  static const String baseUrl = String.fromEnvironment('FYNX_API_BASE_URL');

  /// Whether a base URL was supplied at build time.
  ///
  /// The DI wiring checks this to decide whether the REST data sources can
  /// be used at all, so a build without the define fails with a clear
  /// message rather than a stream of connection errors.
  static bool get isConfigured => baseUrl.isNotEmpty;

  /// How long to wait for the connection itself.
  static const Duration connectTimeout = Duration(seconds: 10);

  /// How long to wait for the response once connected.
  ///
  /// Shorter than the app-wide `AppConstants.networkTimeout` that wraps the
  /// whole repository call, so a stalled socket surfaces as the dio timeout
  /// it is rather than as the outer guard's.
  static const Duration receiveTimeout = Duration(seconds: 15);

  /// How long to wait while sending a body, which for a receipt image is
  /// the slow direction.
  static const Duration sendTimeout = Duration(seconds: 30);
}
