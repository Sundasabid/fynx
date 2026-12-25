import {
  checkReceiptImage,
  MAX_IMAGE_BYTES,
  MIN_IMAGE_BYTES,
  sniffImageType,
} from './receipt-images';
import {
  imageReference,
  parseImageReference,
} from './receipt-storage.service';

/**
 * An uploaded photo is stored on this server and later served back from its
 * own origin, so what the bytes actually are matters more than what the
 * upload claimed they were.
 */
describe('receipt images', () => {
  /** `bytes` long, starting with `header`. */
  const file = (header: number[] | string, bytes = MIN_IMAGE_BYTES + 100) => {
    const buffer = Buffer.alloc(bytes);
    if (typeof header === 'string') buffer.write(header, 0, 'latin1');
    else header.forEach((byte, i) => (buffer[i] = byte));
    return buffer;
  };

  const jpeg = file([0xff, 0xd8, 0xff, 0xe0]);
  const png = file('\x89PNG\r\n\x1a\n');

  describe('sniffImageType', () => {
    it('recognizes what a phone camera produces', () => {
      expect(sniffImageType(jpeg)).toBe('image/jpeg');
      expect(sniffImageType(png)).toBe('image/png');
    });

    it('recognizes WebP and HEIC inside their containers', () => {
      const webp = Buffer.alloc(64);
      webp.write('RIFF', 0, 'latin1');
      webp.write('WEBP', 8, 'latin1');
      expect(sniffImageType(webp)).toBe('image/webp');

      const heic = Buffer.alloc(64);
      heic.write('ftyp', 4, 'latin1');
      heic.write('heic', 8, 'latin1');
      expect(sniffImageType(heic)).toBe('image/heic');
    });

    it('does not recognize an SVG, which can carry script', () => {
      // It would be served from this server's own origin.
      expect(sniffImageType(file('<svg xmlns="http://www.w3.org/2000/svg">'))).
        toBeNull();
    });

    it('does not recognize a PDF, a zip or an ELF binary', () => {
      expect(sniffImageType(file('%PDF-1.7 and more'))).toBeNull();
      expect(sniffImageType(file([0x50, 0x4b, 0x03, 0x04]))).toBeNull();
      expect(sniffImageType(file([0x7f, 0x45, 0x4c, 0x46]))).toBeNull();
    });
  });

  describe('checkReceiptImage', () => {
    it('accepts a photo and reports the type the bytes really are', () => {
      expect(checkReceiptImage(jpeg)).toMatchObject({
        ok: true,
        mimeType: 'image/jpeg',
        extension: 'jpg',
      });
    });

    it('believes the bytes, not the upload, about the format', () => {
      // A PNG uploaded as image/jpeg is stored and served as a PNG, rather
      // than as a file whose contents and content-type disagree.
      expect(checkReceiptImage(png)).toMatchObject({ mimeType: 'image/png' });
    });

    it('refuses a file that is not an image at all', () => {
      expect(checkReceiptImage(file('%PDF-1.7 and more'))).toMatchObject({
        ok: false,
        status: 415,
      });
    });

    it('refuses one past the size cap', () => {
      const huge = Buffer.alloc(MAX_IMAGE_BYTES + 1);
      huge.set([0xff, 0xd8, 0xff], 0);

      expect(checkReceiptImage(huge)).toMatchObject({ ok: false, status: 413 });
    });

    it('refuses something too small to be a photograph', () => {
      expect(checkReceiptImage(Buffer.alloc(16))).toMatchObject({
        ok: false,
        status: 400,
      });
    });

    it('never names a byte count or a format back to the caller', () => {
      const refusals = [
        checkReceiptImage(file('%PDF-1.7 and more')),
        checkReceiptImage(Buffer.alloc(16)),
      ];

      for (const refusal of refusals) {
        const { message } = refusal as { message: string };
        expect(message).not.toMatch(/\d{3,}/);
        expect(message).not.toContain('image/');
      }
    });
  });

  describe('the stored reference', () => {
    it('round-trips', () => {
      const stored = { id: '550e8400-e29b-41d4-a716-446655440000', extension: 'jpg' };

      expect(parseImageReference(imageReference(stored))).toEqual(stored);
    });

    it('is relative, so moving the server does not break saved receipts', () => {
      expect(imageReference({ id: 'abc', extension: 'png' })).toBe(
        'receipts/images/abc.png',
      );
    });

    it.each([
      ['a traversal', 'receipts/images/../../../etc/passwd'],
      ['an absolute path', '/etc/passwd'],
      ['a device path from an old receipt', '/data/user/0/com.fynx.app/x.jpg'],
      ['an http URL', 'https://example.test/x.jpg'],
      ['an empty string', ''],
    ])('refuses %s', (_label, reference) => {
      expect(parseImageReference(reference)).toBeNull();
    });
  });
});
