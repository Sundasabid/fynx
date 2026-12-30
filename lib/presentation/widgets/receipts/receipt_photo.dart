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
/// Repeat reads are cheap: the repository keeps the bytes in a bounded cache,
/// so scrolling the gallery past the same receipt twice, or opening one from
/// the gallery, does not fetch it again. This widget does not know that — a
/// cache policy is not a widget's private state (audit H11).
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
    _bytes = context.read<ReceiptRepository>().readReceiptImage(
      widget.imageReference,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Decoded at the size it is drawn, not the size the camera took it.
    //
    // A phone photo is around 3000 px wide and costs about 36 MB decoded,
    // whatever it is painted into; the gallery draws twelve of them into
    // 180-px tiles. [LayoutBuilder] is what tells this widget how wide its
    // slot actually is, since the same widget serves both the grid and the
    // full-width detail screen (CLAUDE.md §1).
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth;
        final pixels = slot.isFinite
            ? (slot * MediaQuery.devicePixelRatioOf(context)).round()
            : 0;

        return FutureBuilder<Result<Uint8List>>(
          future: _bytes,
          builder: (context, snapshot) {
            final result = snapshot.data;

            if (result == null) return const _PhotoPlaceholder(loading: true);
            if (result case Ok(:final value)) {
              return Image.memory(
                value,
                fit: widget.fit,
                gaplessPlayback: true,
                // Zero when the slot has no width to speak of; `cacheWidth`
                // must be positive, and full size is better than a crash.
                cacheWidth: pixels > 0 ? pixels : null,
              );
            }
            // A receipt whose photo cannot be fetched still has its amount
            // and merchant, so the row shows an icon rather than an error
            // (audit H2).
            return const _PhotoPlaceholder(loading: false);
          },
        );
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
