import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;

/// Shrinks a photo before it is sent anywhere (audit H5, CLAUDE.md §1).
///
/// A phone camera hands back something like 12 megapixels and three to five
/// megabytes. A receipt is text on paper: it reads perfectly at 2000 pixels on
/// its long edge, and the difference is paid for by someone's mobile data
/// allowance in Pakistan, their battery, and the seconds they spend watching a
/// progress bar.
///
/// The picker already asks for a 2000-pixel cap, but the Android ML Kit
/// document scanner — the path most receipts actually take — takes no such
/// argument and returns the full-size capture. This is the floor under both.
///
/// Decoding and re-encoding a photo is tens of milliseconds of pure CPU, which
/// on the UI isolate is several dropped frames, so it runs in
/// [Isolate.run]. Reading and writing the file is I/O and stays here: awaiting
/// it blocks nothing.
class ImageCompressor {
  const ImageCompressor._();

  /// The long edge a stored or uploaded photo is reduced to.
  static const int maxEdge = 2000;

  /// JPEG quality. 82 is the point where artefacts stop being visible on a
  /// photograph of a document while the file is a fraction of the original.
  static const int quality = 82;

  /// Below this there is nothing to gain: re-encoding a small image can make
  /// it bigger, and a thumbnail does not need shrinking.
  static const int _skipBelowBytes = 300 * 1024;

  /// A compressed copy of [path], or [path] itself when compressing it would
  /// not help.
  ///
  /// Never throws. An image this cannot read is an image it has no business
  /// rewriting — an unusual format, or a file the scanner wrote oddly — and
  /// the original is better than an error, because the server validates the
  /// upload anyway and the user's receipt is the point.
  ///
  /// [longEdge], [jpegQuality] and [skipBelowBytes] default to the constants
  /// above and are named so a caller with different needs — a thumbnail, say
  /// — does not have to copy this method.
  static Future<CompressedImage> compress(
    String path, {
    int longEdge = maxEdge,
    int jpegQuality = quality,
    int skipBelowBytes = _skipBelowBytes,
  }) async {
    final file = File(path);

    final Uint8List original;
    try {
      final length = await file.length();
      if (length < skipBelowBytes) {
        return CompressedImage(path: path, mimeType: _mimeTypeOf(path));
      }
      original = await file.readAsBytes();
    } on IOException {
      return CompressedImage(path: path, mimeType: _mimeTypeOf(path));
    }

    final Uint8List? smaller;
    try {
      smaller = await Isolate.run(
        () => _shrink(original, longEdge, jpegQuality),
      );
    } on Object {
      // Isolate.run rethrows whatever the body threw, including the image
      // package's own ImageException. Any of them mean the same thing here.
      return CompressedImage(path: path, mimeType: _mimeTypeOf(path));
    }

    // Re-encoding can grow a file that was already well compressed. Sending
    // the larger of the two would be the opposite of the point.
    if (smaller == null || smaller.length >= original.length) {
      return CompressedImage(path: path, mimeType: _mimeTypeOf(path));
    }

    try {
      final target = File(
        p.join(
          Directory.systemTemp.path,
          'fynx-${DateTime.now().microsecondsSinceEpoch}.jpg',
        ),
      );
      await target.writeAsBytes(smaller, flush: true);
      return CompressedImage(
        path: target.path,
        mimeType: 'image/jpeg',
        isTemporary: true,
      );
    } on IOException {
      return CompressedImage(path: path, mimeType: _mimeTypeOf(path));
    }
  }

  /// What the file actually is, read from its name.
  ///
  /// The upload used to say `image/jpeg` for everything, which is wrong for
  /// the PNG the scanner writes on some devices and leaves the server
  /// guessing. `application/octet-stream` is the honest answer when the name
  /// says nothing.
  static String _mimeTypeOf(String path) =>
      lookupMimeType(path) ?? 'application/octet-stream';

  /// Runs on its own isolate: no Flutter, no I/O, no shared state.
  static Uint8List? _shrink(Uint8List bytes, int longEdge, int jpegQuality) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    final isLandscape = decoded.width >= decoded.height;
    final currentLongEdge = isLandscape ? decoded.width : decoded.height;

    final resized = currentLongEdge <= longEdge
        ? decoded
        : img.copyResize(
            decoded,
            width: isLandscape ? longEdge : null,
            height: isLandscape ? null : longEdge,
            // Cubic over the default nearest-neighbour: nearest leaves small
            // text on a receipt jagged enough to hurt the OCR pass.
            interpolation: img.Interpolation.cubic,
          );

    return img.encodeJpg(resized, quality: jpegQuality);
  }
}

/// The file to send, and what to call it.
class CompressedImage {
  const CompressedImage({
    required this.path,
    required this.mimeType,
    this.isTemporary = false,
  });

  final String path;
  final String mimeType;

  /// True when [path] is a copy this class wrote and the caller should delete
  /// once it has been sent. False when it is the caller's own file, which is
  /// not ours to remove.
  final bool isTemporary;

  /// Removes the copy, if there is one. Never throws: a leftover file in the
  /// system temp directory is the OS's problem, and failing an upload that
  /// already succeeded over it would be absurd.
  Future<void> dispose() async {
    if (!isTemporary) return;
    try {
      await File(path).delete();
    } on IOException {
      // Nothing to do and nothing worth saying.
    }
  }
}
