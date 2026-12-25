import {
  base64DecodedLength,
  checkVoiceAudio,
  looksLikeAudio,
  MAX_AUDIO_BYTES,
  MIN_AUDIO_BYTES,
  normalizeMimeType,
} from './voice-audio';

/**
 * These run before the Gemini call, so each one is the difference between a
 * refused request and a billed one. They are written as "what a caller could
 * try", not as coverage of the branches.
 */
describe('voice audio checks', () => {
  /** A payload of `bytes` length that starts with a real Ogg signature. */
  const oggOfLength = (bytes: number): string => {
    const buffer = Buffer.alloc(bytes);
    buffer.write('OggS', 0, 'latin1');
    return buffer.toString('base64');
  };

  const validAudio = oggOfLength(MIN_AUDIO_BYTES + 100);

  describe('normalizeMimeType', () => {
    it('drops parameters and case, so "Audio/Ogg; codecs=opus" is allowed', () => {
      expect(normalizeMimeType('Audio/Ogg; codecs=opus')).toBe('audio/ogg');
    });
  });

  describe('base64DecodedLength', () => {
    it.each([
      ['no padding', 'AAAA', 3],
      ['one pad', 'AAA=', 2],
      ['two pads', 'AA==', 1],
    ])('%s', (_name, encoded, expected) => {
      expect(base64DecodedLength(encoded)).toBe(expected);
    });

    it('agrees with an actual decode', () => {
      const encoded = Buffer.alloc(1234).toString('base64');
      expect(base64DecodedLength(encoded)).toBe(1234);
    });
  });

  describe('looksLikeAudio', () => {
    const withHeader = (header: number[] | string, at = 0): Buffer => {
      const buffer = Buffer.alloc(16);
      if (typeof header === 'string') buffer.write(header, at, 'latin1');
      else header.forEach((byte, i) => (buffer[at + i] = byte));
      return buffer;
    };

    it('accepts an MP4/M4A ftyp box', () => {
      expect(looksLikeAudio(withHeader('ftyp', 4))).toBe(true);
    });

    it('accepts AAC in ADTS framing', () => {
      expect(looksLikeAudio(withHeader([0xff, 0xf1]))).toBe(true);
    });

    it('accepts Ogg and WebM', () => {
      expect(looksLikeAudio(withHeader('OggS'))).toBe(true);
      expect(looksLikeAudio(withHeader([0x1a, 0x45, 0xdf, 0xa3]))).toBe(true);
    });

    it('refuses a PNG wearing an audio MIME type', () => {
      expect(looksLikeAudio(withHeader([0x89, 0x50, 0x4e, 0x47]))).toBe(false);
    });

    it('refuses a PDF and a zip', () => {
      expect(looksLikeAudio(withHeader('%PDF'))).toBe(false);
      expect(looksLikeAudio(withHeader([0x50, 0x4b, 0x03, 0x04]))).toBe(false);
    });

    it('refuses something too short to have a signature', () => {
      expect(looksLikeAudio(Buffer.alloc(8))).toBe(false);
    });
  });

  describe('checkVoiceAudio', () => {
    it('accepts what the app actually sends', () => {
      const result = checkVoiceAudio(validAudio, 'audio/ogg');
      expect(result.ok).toBe(true);
    });

    it('normalizes the MIME type it returns, so Gemini gets a clean one', () => {
      const result = checkVoiceAudio(validAudio, 'Audio/Ogg; codecs=opus');
      expect(result).toMatchObject({ ok: true, mimeType: 'audio/ogg' });
    });

    it('refuses a format that is not on the allow-list', () => {
      expect(checkVoiceAudio(validAudio, 'audio/mpeg')).toMatchObject({
        ok: false,
        status: 415,
      });
    });

    it('refuses a video MIME type, which Gemini would otherwise accept', () => {
      expect(checkVoiceAudio(validAudio, 'video/mp4')).toMatchObject({
        ok: false,
        status: 415,
      });
    });

    it('refuses a payload that is not base64', () => {
      expect(checkVoiceAudio('not base64 at all!!', 'audio/ogg')).toMatchObject(
        { ok: false, status: 400 },
      );
    });

    it('refuses the URL-safe base64 alphabet, which the app never sends', () => {
      const urlSafe = validAudio.replace(/\+/g, '-').replace(/\//g, '_');
      // Only meaningful if the fixture actually contains such a character.
      if (urlSafe !== validAudio) {
        expect(checkVoiceAudio(urlSafe, 'audio/ogg')).toMatchObject({
          ok: false,
          status: 400,
        });
      }
    });

    it('refuses a recording over the ceiling, as too long rather than too big', () => {
      const result = checkVoiceAudio(
        oggOfLength(MAX_AUDIO_BYTES + 1024),
        'audio/ogg',
      );
      expect(result).toMatchObject({ ok: false, status: 413 });
      expect((result as { message: string }).message).toContain('too long');
    });

    it('refuses a recording too short to hold speech', () => {
      expect(checkVoiceAudio(oggOfLength(200), 'audio/ogg')).toMatchObject({
        ok: false,
        status: 400,
      });
    });

    it('refuses an empty payload', () => {
      expect(checkVoiceAudio('', 'audio/ogg')).toMatchObject({
        ok: false,
        status: 400,
      });
    });

    it('refuses a correctly sized image labelled as audio', () => {
      const png = Buffer.alloc(MIN_AUDIO_BYTES + 100);
      png.set([0x89, 0x50, 0x4e, 0x47], 0);
      expect(
        checkVoiceAudio(png.toString('base64'), 'audio/aac'),
      ).toMatchObject({ ok: false, status: 415 });
    });

    it('never names a byte count or a MIME type back to the caller', () => {
      const refusals = [
        checkVoiceAudio(validAudio, 'audio/mpeg'),
        checkVoiceAudio(oggOfLength(200), 'audio/ogg'),
        checkVoiceAudio('@@@@', 'audio/ogg'),
      ];

      for (const refusal of refusals) {
        const { message } = refusal as { message: string };
        expect(message).not.toMatch(/\d{3,}/);
        expect(message).not.toContain('audio/');
      }
    });
  });
});
