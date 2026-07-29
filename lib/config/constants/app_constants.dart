class AppConstants {
  AppConstants._();

  /// Default timeout for Firestore/Auth reads and writes. Without this,
  /// an offline moment mid-request leaves the calling Future — and whatever
  /// loading spinner is waiting on it — hanging indefinitely.
  static const Duration networkTimeout = Duration(seconds: 20);

  static const String timeoutMessage =
      'Connection timed out. Please check your internet and try again.';
}
