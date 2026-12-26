import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:penny/core/utils/image_compressor.dart';

void main() {
  late Directory workspace;

  setUp(() {
    workspace = Directory.systemTemp.createTempSync('fynx-compress');
  });

  tearDown(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  /// A noisy JPEG, so it does not compress away to nothing.
  ///
  /// Kept around a megapixel and tested against a small cap rather than the
  /// production 2000: decoding and resizing a real 12 MP capture takes about
  /// thirty seconds in the test VM, and the behaviour under test is the same
  /// arithmetic either way.
  File photo(String name, {required int width, required int height}) {
    final image = img.Image(width: width, height: height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        image.setPixelRgb(x, y, (x * 7) % 256, (y * 11) % 256, (x + y) % 256);
      }
    }
    return File('${workspace.path}/$name')
      ..writeAsBytesSync(img.encodeJpg(image, quality: 100));
  }

  /// A file big enough that the small-file shortcut does not take it.
  File padded(String name, {int bytes = 400 * 1024}) =>
      File('${workspace.path}/$name')..writeAsBytesSync(Uint8List(bytes));

  group('resizing', () {
    test('brings a landscape photo down to the long-edge cap', () async {
      final original = photo('big.jpg', width: 1200, height: 800);
      final originalBytes = original.lengthSync();

      final result = await ImageCompressor.compress(
        original.path,
        longEdge: 400,
      );
      addTearDown(result.dispose);

      expect(result.isTemporary, isTrue, reason: 'a copy, not the original');
      expect(result.path, isNot(original.path));
      expect(File(result.path).lengthSync(), lessThan(originalBytes));

      final decoded = img.decodeImage(File(result.path).readAsBytesSync())!;
      expect(decoded.width, 400);
      expect(decoded.height, 267, reason: 'the aspect ratio is kept, rounded');
    });

    test('measures the long edge whichever way the photo is turned', () async {
      final portrait = photo('tall.jpg', width: 800, height: 1200);

      final result = await ImageCompressor.compress(
        portrait.path,
        longEdge: 400,
      );
      addTearDown(result.dispose);

      final decoded = img.decodeImage(File(result.path).readAsBytesSync())!;
      expect(decoded.height, 400);
      expect(decoded.width, 267);
    });

    test('does not enlarge a photo already under the cap', () async {
      final original = photo('wide.jpg', width: 900, height: 600);

      final result = await ImageCompressor.compress(
        original.path,
        longEdge: 2000,
      );
      addTearDown(result.dispose);

      final decoded = img.decodeImage(File(result.path).readAsBytesSync())!;
      expect(decoded.width, 900);
      expect(decoded.height, 600);
    });
  });

  group('when there is nothing to gain', () {
    test('leaves a file under the threshold alone', () async {
      final small = photo('small.jpg', width: 200, height: 200);

      final result = await ImageCompressor.compress(small.path);

      expect(result.path, small.path);
      expect(result.isTemporary, isFalse);
      expect(small.existsSync(), isTrue);
    });

    test('returns the original when the bytes are not an image', () async {
      final notAnImage = padded('notes.jpg');

      final result = await ImageCompressor.compress(notAnImage.path);

      expect(result.path, notAnImage.path);
      expect(result.isTemporary, isFalse);
      expect(notAnImage.existsSync(), isTrue, reason: 'nothing was deleted');
    });

    test('returns the original when the file is not there', () async {
      final missing = '${workspace.path}/gone.jpg';

      final result = await ImageCompressor.compress(missing);

      expect(result.path, missing);
      expect(result.isTemporary, isFalse);
    });

    test('keeps the original when re-encoding would make it bigger', () async {
      // Already under the cap and saved at the top quality, so a second pass
      // can only add bytes. The larger of the two must not be what is sent.
      final original = photo('fine.jpg', width: 900, height: 700);

      final result = await ImageCompressor.compress(
        original.path,
        longEdge: 2000,
        jpegQuality: 100,
      );
      addTearDown(result.dispose);

      expect(
        File(result.path).lengthSync(),
        lessThanOrEqualTo(original.lengthSync()),
      );
    });
  });

  group('mime type', () {
    test('is read from the name, not assumed to be JPEG', () async {
      final png = padded('scan.png');

      final result = await ImageCompressor.compress(png.path);

      expect(result.mimeType, 'image/png');
    });

    test("is a compressed copy's own type, not the original's", () async {
      final original = photo('big.png', width: 1200, height: 600);

      final result = await ImageCompressor.compress(
        original.path,
        longEdge: 400,
      );
      addTearDown(result.dispose);

      // The copy is re-encoded as JPEG whatever went in, so it must not go on
      // calling itself a PNG.
      expect(result.isTemporary, isTrue);
      expect(result.mimeType, 'image/jpeg');
    });

    test('falls back to octet-stream for a name that says nothing', () async {
      final nameless = padded('receipt');

      final result = await ImageCompressor.compress(nameless.path);

      expect(result.mimeType, 'application/octet-stream');
    });
  });

  group('dispose', () {
    test('removes the copy it made and nothing else', () async {
      final original = photo('big.jpg', width: 1200, height: 800);

      final result = await ImageCompressor.compress(
        original.path,
        longEdge: 400,
      );
      expect(File(result.path).existsSync(), isTrue);

      await result.dispose();

      expect(File(result.path).existsSync(), isFalse);
      expect(original.existsSync(), isTrue, reason: 'not ours to delete');
    });

    test("leaves the caller's own file alone", () async {
      final small = photo('small.jpg', width: 200, height: 200);

      final result = await ImageCompressor.compress(small.path);
      await result.dispose();

      expect(small.existsSync(), isTrue);
    });

    test('is safe to call twice', () async {
      final original = photo('big.jpg', width: 1200, height: 800);

      final result = await ImageCompressor.compress(
        original.path,
        longEdge: 400,
      );
      await result.dispose();

      await expectLater(result.dispose(), completes);
    });
  });
}
