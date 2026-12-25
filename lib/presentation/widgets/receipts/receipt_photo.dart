import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/repositories/receipt_repository.dart';

/// A stored receipt photo.
///
/// The photo lives on the server, behind an authenticated route, so it is
/// fetched through the repository rather than by handing a URL to
/// `Image.network`. That keeps the access token in the one place that knows
/// about tokens — the HTTP client's interceptor — instead of giving every
/// image widget a header to carry and a refresh to get wrong (CLAUDE.md §4).
///
/// Bytes are kept in a small process-wide cache keyed by the reference, so
/// scrolling the gallery past the same receipt twice, or opening one from the
/// gallery, does not fetch it again. The cache is bounded: receipts are a few
/// hundred kilobytes each and a gallery can be long.
class ReceiptPhoto extends StatefulWidget {
  const ReceiptPhoto({
    super.key,
    required this.imageReference,
    this.fit = BoxFit.cover,
  });

  /// `receipts/images/<id>.<ext>`, as stored on the receipt.
  final String imageReference;

  final BoxFit fit;

  @override
  State<ReceiptPhoto> createState() => _ReceiptPhotoState();
}

class _ReceiptPhotoState extends State<ReceiptPhoto> {
  Future<Result<Uint8List>>? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReceiptPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A recycled list item pointed at a different receipt.
    if (oldWidget.imageReference != widget.imageReference) _load();
  }

  void _load() {
    final cached = _ReceiptPhotoCache.instance.get(widget.imageReference);
    if (cached != null) {
      _bytes = Future.value(Ok(cached));
      return;
    }

    _bytes = context
        .read<ReceiptRepository>()
        .readReceiptImage(widget.imageReference)
        .then((result) {
          if (result case Ok(:final value)) {
            _ReceiptPhotoCache.instance.put(widget.imageReference, value);
          }
          return result;
        });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Result<Uint8List>>(
      future: _bytes,
      builder: (context, snapshot) {
        final result = snapshot.data;

        if (result == null) return const _PhotoPlaceholder(loading: true);
        if (result case Ok(:final value)) {
          return Image.memory(value, fit: widget.fit, gaplessPlayback: true);
        }
        // A receipt whose photo cannot be fetched still has its amount and
        // merchant, so the row shows an icon rather than an error (audit H2).
        return const _PhotoPlaceholder(loading: false);
      },
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: loading
            ? SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.outline,
                ),
              )
            : Icon(
                Icons.receipt_long_rounded,
                size: 40,
                color: scheme.outlineVariant,
                // The gallery is a grid of these, so each one needs to say
                // what it is to a screen reader (CLAUDE.md §11).
                semanticLabel: 'Receipt photo unavailable',
              ),
      ),
    );
  }
}

/// A bounded, process-wide cache of fetched photos.
///
/// Flutter's own `ImageCache` sits behind `ImageProvider`, which this does not
/// use — the bytes come from the repository, not from a URL — so the caching
/// is here. Least-recently-used, dropped by total bytes rather than by count,
/// because receipt photos vary from 40 KB to a megabyte and a count-based
/// limit would either hold too much or too little.
class _ReceiptPhotoCache {
  _ReceiptPhotoCache._();

  static final _ReceiptPhotoCache instance = _ReceiptPhotoCache._();

  /// About twenty photos' worth. Small enough not to matter next to the
  /// decoded images Flutter is already holding for the same pictures.
  static const int _maxBytes = 12 * 1024 * 1024;

  final Map<String, Uint8List> _entries = {};
  int _bytes = 0;

  Uint8List? get(String reference) {
    final found = _entries.remove(reference);
    if (found == null) return null;
    // Re-inserting moves it to the end, which is what makes this LRU: Dart's
    // Map keeps insertion order.
    _entries[reference] = found;
    return found;
  }

  void put(String reference, Uint8List value) {
    if (value.length > _maxBytes) return;

    final existing = _entries.remove(reference);
    if (existing != null) _bytes -= existing.length;

    _entries[reference] = value;
    _bytes += value.length;

    while (_bytes > _maxBytes && _entries.isNotEmpty) {
      final oldest = _entries.keys.first;
      _bytes -= _entries.remove(oldest)!.length;
    }
  }
}
