class AppConstants {
  AppConstants._();

  /// Default timeout for Firestore/Auth reads and writes. Without this,
  /// an offline moment mid-request leaves the calling Future — and whatever
  /// loading spinner is waiting on it — hanging indefinitely.
  static const Duration networkTimeout = Duration(seconds: 20);

  /// How long to wait after the last keystroke before searching.
  ///
  /// Search goes to the backend now (audit H6), so firing on every character
  /// would be one query per letter typed (CLAUDE.md §1).
  static const Duration searchDebounce = Duration(milliseconds: 300);

  static const String timeoutMessage =
      'Connection timed out. Please check your internet and try again.';
}
