import 'dart:typed_data';

/// A bounded, process-wide cache of fetched receipt photos.
///
/// This lived inside the `ReceiptPhoto` widget, which made a cache policy part
/// of a widget's private state (CLAUDE.md §7) and meant the gallery's
/// thumbnails and the detail screen's full-size photo each learned about
/// caching separately. It is data-layer work: the repository consults it, so
/// every caller shares one cache and no widget knows there is one.
///
/// Flutter's own [ImageCache] sits behind `ImageProvider`, which these bytes
/// do not go through — the photos come from an authenticated route, not a URL
/// — so the caching has to be here.
///
/// Least-recently-used, bounded by total bytes rather than by count: receipt
/// photos run from 40 KB to a megabyte, and a count-based limit would either
/// hold too much or too little.
class ReceiptImageCache {
  ReceiptImageCache({this.maxBytes = _defaultMaxBytes});

  /// About twenty photos' worth. Small next to the decoded images Flutter is
  /// already holding for the same pictures.
  static const int _defaultMaxBytes = 12 * 1024 * 1024;

  final int maxBytes;

  final Map<String, Uint8List> _entries = {};
  int _bytes = 0;

  /// How much is held right now, for a test to assert on.
  int get heldBytes => _bytes;

  Uint8List? get(String reference) {
    final found = _entries.remove(reference);
    if (found == null) return null;
    // Re-inserting moves it to the end, which is what makes this LRU: Dart's
    // Map keeps insertion order.
    _entries[reference] = found;
    return found;
  }

  void put(String reference, Uint8List value) {
    // One photo larger than the whole budget would evict everything else and
    // then itself, so it is simply not cached.
    if (value.length > maxBytes) return;

    final existing = _entries.remove(reference);
    if (existing != null) _bytes -= existing.length;

    _entries[reference] = value;
    _bytes += value.length;

    while (_bytes > maxBytes && _entries.length > 1) {
      final oldest = _entries.keys.first;
      _bytes -= _entries.remove(oldest)!.length;
    }
  }

  /// Drops everything. Called on logout: a receipt photo is a record of what
  /// someone bought, and it must not survive the account it belongs to
  /// (CLAUDE.md §4).
  void clear() {
    _entries.clear();
    _bytes = 0;
  }
}
