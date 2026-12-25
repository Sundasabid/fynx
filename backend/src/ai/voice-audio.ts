/**
 * Checks a base64 voice note before any of it reaches a model.
 *
 * This is the one place where bytes from a phone are inspected, and it runs
 * before the Gemini call, because that call costs money per request: an
 * account with a stolen token should not be able to spend it by posting a
 * 4 MB PDF labelled `audio/aac`.
 *
 * The checks are ordered cheapest first — declared type, then encoding, then
 * length arithmetic, then a twelve-byte decode for the container signature —
 * so the expensive ones only run on a payload that has already looked right.
 *
 * Ported from the `extract-transaction` Supabase Edge Function, which is
 * being retired with the rest of Firebase. The limits are unchanged except
 * for the ceiling, which now matches the app's own cap.
 */

/**
 * The largest recording accepted, matching `VoiceRemoteDataSource
 * .maxAudioBytes` in the app so the two cannot disagree about what will be
 * refused. The app stops at 120 s of 128 kbps audio, about 1.9 MB; the rest
 * is headroom for container overhead.
 */
export const MAX_AUDIO_BYTES = 4 * 1024 * 1024;

/** Smaller than any real recording: half a second of speech is about 8 KB. */
export const MIN_AUDIO_BYTES = 1024;

/**
 * The longest base64 string that can hold `MAX_AUDIO_BYTES`, so the DTO can
 * refuse an oversized payload by its length alone.
 */
export const MAX_VOICE_AUDIO_BASE64_LENGTH =
  Math.ceil(MAX_AUDIO_BYTES / 3) * 4;

/**
 * The JSON body ceiling for the voice route. base64 inflates by 4/3, and the
 * envelope around it needs a little room.
 */
export const MAX_VOICE_BODY_BYTES =
  Math.ceil(MAX_AUDIO_BYTES / 3) * 4 + 16 * 1024;

/**
 * Exactly what the app records: AAC normally, Ogg/Opus from the fallback
 * encoder. An allow-list rather than a deny-list, so a format neither side
 * has thought about is refused rather than relayed.
 */
export const ALLOWED_AUDIO_MIME_TYPES: readonly string[] = [
  'audio/aac',
  'audio/ogg',
];

/** Standard base64, padded. No URL-safe alphabet: the app sends neither. */
const BASE64_PATTERN = /^[A-Za-z0-9+/]+={0,2}$/;

/** Lower-cases and drops parameters: `Audio/Ogg; codecs=opus` -> `audio/ogg`. */
export function normalizeMimeType(mimeType: string): string {
  return mimeType.split(';')[0].trim().toLowerCase();
}

/** Decoded byte length of padded standard base64, without decoding it. */
export function base64DecodedLength(encoded: string): number {
  const padding = encoded.endsWith('==') ? 2 : encoded.endsWith('=') ? 1 : 0;
  return (encoded.length / 4) * 3 - padding;
}

/**
 * True when the first bytes match an audio container this service expects:
 * MP4/M4A (what the recorder writes for AAC on both platforms), raw AAC in
 * ADTS or ADIF framing, Ogg, or WebM/Matroska.
 *
 * A signature is not proof of a well-formed file — it is proof that the
 * payload is not an image, a PDF or a zip wearing an audio MIME type, which
 * is what this is for.
 */
export function looksLikeAudio(bytes: Buffer): boolean {
  if (bytes.length < 12) return false;

  // MP4 / M4A: the `ftyp` box follows a four-byte size.
  if (bytes.toString('latin1', 4, 8) === 'ftyp') return true;
  // AAC ADTS: twelve sync bits, then a two-bit layer field that must be zero.
  if (bytes[0] === 0xff && (bytes[1] & 0xf6) === 0xf0) return true;
  if (bytes.toString('latin1', 0, 4) === 'ADIF') return true;
  if (bytes.toString('latin1', 0, 4) === 'OggS') return true;
  if (
    bytes[0] === 0x1a &&
    bytes[1] === 0x45 &&
    bytes[2] === 0xdf &&
    bytes[3] === 0xa3
  ) {
    return true; // WebM / Matroska
  }

  return false;
}

export type AudioCheck =
  | { ok: true; audio: string; mimeType: string; byteLength: number }
  | { ok: false; status: number; message: string };

/**
 * Validates one `{ audio, mimeType }` pair.
 *
 * Returns a status and a message rather than throwing, so the caller decides
 * which HTTP exception to raise and the messages stay together here, where
 * they can be read as a set. Every message is one a person can act on; none
 * of them name a byte count or a MIME type back at the client.
 */
export function checkVoiceAudio(audio: string, mimeType: string): AudioCheck {
  const normalized = normalizeMimeType(mimeType);
  if (!ALLOWED_AUDIO_MIME_TYPES.includes(normalized)) {
    return {
      ok: false,
      status: 415,
      message: 'That recording format is not supported.',
    };
  }

  if (audio.length === 0 || audio.length % 4 !== 0) {
    return {
      ok: false,
      status: 400,
      message: 'That recording could not be read.',
    };
  }

  // Tested after the cheap length check, because a regular expression over
  // five megabytes of text is the expensive part of this function.
  if (!BASE64_PATTERN.test(audio)) {
    return {
      ok: false,
      status: 400,
      message: 'That recording could not be read.',
    };
  }

  const byteLength = base64DecodedLength(audio);
  if (byteLength > MAX_AUDIO_BYTES) {
    return {
      ok: false,
      status: 413,
      message: 'That recording is too long. Try a shorter one.',
    };
  }
  if (byteLength < MIN_AUDIO_BYTES) {
    return {
      ok: false,
      status: 400,
      message: 'That recording came out empty. Try again.',
    };
  }

  // Sixteen base64 characters decode to twelve bytes, which is all the
  // signature check needs; the rest is never decoded here.
  const head = Buffer.from(audio.slice(0, 16), 'base64');
  if (!looksLikeAudio(head)) {
    return {
      ok: false,
      status: 415,
      message: 'That recording format is not supported.',
    };
  }

  return { ok: true, audio, mimeType: normalized, byteLength };
}
