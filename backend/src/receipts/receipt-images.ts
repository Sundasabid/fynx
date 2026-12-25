/**
 * What counts as a receipt photo.
 *
 * The same shape as the voice note's check, for the same reason: the declared
 * content type is a label a client chose, and the bytes are what the server
 * is about to store and hand to a model.
 */

/**
 * 8 MiB. The app's picker already caps the long edge at 2000 px, which puts a
 * JPEG well under 2 MB; the rest is headroom for a phone that writes an
 * uncompressed PNG.
 */
export const MAX_IMAGE_BYTES = 8 * 1024 * 1024;

/** Smaller than any photograph: a 1x1 JPEG is about 300 bytes. */
export const MIN_IMAGE_BYTES = 512;

/**
 * What the camera and the gallery picker produce, and what Gemini accepts.
 * An allow-list, so a format nobody has thought about is refused rather than
 * stored and later served back to a browser.
 *
 * SVG is deliberately absent: it is a document that can carry script, and it
 * would be served from this server's own origin.
 */
export const ALLOWED_IMAGE_TYPES: ReadonlyMap<string, string> = new Map([
  ['image/jpeg', 'jpg'],
  ['image/png', 'png'],
  ['image/webp', 'webp'],
  ['image/heic', 'heic'],
]);

/** The reverse map, for serving a stored file back with the right type. */
export const TYPE_BY_EXTENSION: ReadonlyMap<string, string> = new Map(
  [...ALLOWED_IMAGE_TYPES].map(([type, extension]) => [extension, type]),
);

/**
 * Reads the format out of the first bytes, ignoring what the client claimed.
 *
 * Returns the MIME type the bytes actually are, or null. The answer, not the
 * header, is what gets stored, so a PNG uploaded as `image/jpeg` is stored and
 * served as a PNG rather than as a file whose contents and type disagree.
 */
export function sniffImageType(bytes: Buffer): string | null {
  if (bytes.length < 16) return null;

  // JPEG: SOI marker.
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return 'image/jpeg';
  }

  // PNG: the 8-byte signature.
  if (
    bytes.toString('latin1', 0, 8) === '\x89PNG\r\n\x1a\n'
  ) {
    return 'image/png';
  }

  // WebP and HEIC both sit in containers: RIFF….WEBP and ….ftypheic/heix/mif1.
  if (
    bytes.toString('latin1', 0, 4) === 'RIFF' &&
    bytes.toString('latin1', 8, 12) === 'WEBP'
  ) {
    return 'image/webp';
  }

  if (bytes.toString('latin1', 4, 8) === 'ftyp') {
    const brand = bytes.toString('latin1', 8, 12);
    if (['heic', 'heix', 'hevc', 'mif1', 'msf1'].includes(brand)) {
      return 'image/heic';
    }
  }

  return null;
}

export type ImageCheck =
  | { ok: true; mimeType: string; extension: string }
  | { ok: false; status: number; message: string };

/**
 * Validates one uploaded file.
 *
 * As with the voice note, this returns a status and a message rather than
 * throwing: the messages read better as a set, and none of them names a byte
 * count or a format back at the caller.
 */
export function checkReceiptImage(bytes: Buffer): ImageCheck {
  if (bytes.length > MAX_IMAGE_BYTES) {
    return {
      ok: false,
      status: 413,
      message: 'That photo is too large. Try taking it again.',
    };
  }
  if (bytes.length < MIN_IMAGE_BYTES) {
    return {
      ok: false,
      status: 400,
      message: 'That photo could not be read. Try taking it again.',
    };
  }

  const sniffed = sniffImageType(bytes);
  if (!sniffed) {
    return {
      ok: false,
      status: 415,
      message: 'That file is not a photo Fynx can read.',
    };
  }

  const extension = ALLOWED_IMAGE_TYPES.get(sniffed);
  if (!extension) {
    return {
      ok: false,
      status: 415,
      message: 'That file is not a photo Fynx can read.',
    };
  }

  return { ok: true, mimeType: sniffed, extension };
}
