// Audit reference: AUDIT_REPORT.md — H11, CLAUDE.md §7 (cache policy is a data
// concern, not a widget's private state).
//
// This cache lived inside the ReceiptPhoto widget, where none of it could be
// tested: the eviction rule, the LRU order and the oversized-photo case were
// all reachable only by scrolling a gallery.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:penny/data/datasources/receipt_image_cache.dart';

Uint8List _photo(int bytes) => Uint8List(bytes);

void main() {
  test('a stored photo comes back', () {
    final cache = ReceiptImageCache();

    cache.put('a.jpg', _photo(100));

    expect(cache.get('a.jpg'), isNotNull);
    expect(cache.get('a.jpg')!.length, 100);
  });

  test('a photo that was never stored is null, not an error', () {
    expect(ReceiptImageCache().get('nothing.jpg'), isNull);
  });

  test('the oldest photo goes first when the budget is reached', () {
    final cache = ReceiptImageCache(maxBytes: 300);

    cache.put('a.jpg', _photo(100));
    cache.put('b.jpg', _photo(100));
    cache.put('c.jpg', _photo(100));
    cache.put('d.jpg', _photo(100));

    expect(cache.get('a.jpg'), isNull, reason: 'the oldest was dropped');
    expect(cache.get('d.jpg'), isNotNull);
    expect(cache.heldBytes, lessThanOrEqualTo(300));
  });

  test(
    'reading a photo makes it the newest, so it survives the next evict',
    () {
      final cache = ReceiptImageCache(maxBytes: 300);

      cache.put('a.jpg', _photo(100));
      cache.put('b.jpg', _photo(100));
      cache.put('c.jpg', _photo(100));

      // Scrolling back up to the first receipt.
      cache.get('a.jpg');
      cache.put('d.jpg', _photo(100));

      expect(cache.get('a.jpg'), isNotNull, reason: 'recently looked at');
      expect(cache.get('b.jpg'), isNull, reason: 'now the oldest');
    },
  );

  test('storing the same photo twice does not count it twice', () {
    final cache = ReceiptImageCache(maxBytes: 300);

    cache.put('a.jpg', _photo(100));
    cache.put('a.jpg', _photo(100));

    expect(cache.heldBytes, 100);
  });

  test('a photo bigger than the whole budget is not held at all', () {
    final cache = ReceiptImageCache(maxBytes: 300);

    cache.put('small.jpg', _photo(100));
    cache.put('huge.jpg', _photo(500));

    // Caching it would evict everything else and then itself.
    expect(cache.get('huge.jpg'), isNull);
    expect(cache.get('small.jpg'), isNotNull);
  });

  test('a photo at exactly the budget is held, and alone', () {
    final cache = ReceiptImageCache(maxBytes: 300);

    cache.put('a.jpg', _photo(100));
    cache.put('big.jpg', _photo(300));

    expect(cache.get('big.jpg'), isNotNull);
    expect(cache.get('a.jpg'), isNull);
  });

  test('clear leaves nothing behind', () {
    final cache = ReceiptImageCache();

    cache.put('a.jpg', _photo(100));
    cache.clear();

    // A receipt photo is a record of what someone bought; it must not outlive
    // the account it belongs to (CLAUDE.md §4).
    expect(cache.get('a.jpg'), isNull);
    expect(cache.heldBytes, 0);
  });
}
