import { ConfigService } from '@nestjs/config';
import { mkdtemp, readdir, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { ReceiptStorageService } from './receipt-storage.service';

/**
 * Against a real temporary directory rather than a mocked `fs`: what is being
 * checked is which paths this class will and will not touch, and a mock would
 * only prove it called the functions it was mocked to call.
 */
describe('ReceiptStorageService', () => {
  const alice = '11111111-1111-4111-8111-111111111111';
  const bob = '22222222-2222-4222-8222-222222222222';

  let root: string;
  let storage: ReceiptStorageService;

  beforeEach(async () => {
    root = await mkdtemp(join(tmpdir(), 'fynx-storage-'));
    storage = new ReceiptStorageService({
      get: () => root,
    } as unknown as ConfigService);
  });

  afterEach(async () => {
    await rm(root, { recursive: true, force: true });
  });

  const bytes = Buffer.from('not really a jpeg, but bytes all the same');

  it('stores a photo under the user it belongs to and reads it back', async () => {
    const stored = await storage.save(alice, bytes, 'jpg');

    const read = await storage.read(alice, stored.id, 'jpg');
    expect(read?.bytes).toEqual(bytes);
    expect(read?.mimeType).toBe('image/jpeg');

    expect(await readdir(join(root, 'receipts'))).toEqual([alice]);
  });

  it('names the file itself, never after the upload', async () => {
    const stored = await storage.save(alice, bytes, 'jpg');

    expect(stored.id).toMatch(/^[0-9a-f-]{36}$/);
    expect(await readdir(join(root, 'receipts', alice))).toEqual([
      `${stored.id}.jpg`,
    ]);
  });

  it("will not read another user's photo, even with the right id", async () => {
    // Ownership is structural: Bob's id names nothing inside Alice's folder,
    // so there is no ownership check to forget.
    const bobs = await storage.save(bob, bytes, 'jpg');

    expect(await storage.read(alice, bobs.id, 'jpg')).toBeNull();
    expect(await storage.read(bob, bobs.id, 'jpg')).not.toBeNull();
  });

  it('answers null for a photo that is not there', async () => {
    expect(
      await storage.read(alice, '33333333-3333-4333-8333-333333333333', 'jpg'),
    ).toBeNull();
  });

  describe('refuses to touch anything outside the storage root', () => {
    beforeEach(async () => {
      await writeFile(join(root, 'secret.txt'), 'should never be read');
    });

    it.each([
      ['a traversal in the id', '../../secret'],
      ['an absolute id', '/etc/passwd'],
      ['a null byte', 'abc\0.jpg'],
      ['an id that is not a UUID', 'secret'],
    ])('%s', async (_label, id) => {
      expect(await storage.read(alice, id, 'txt')).toBeNull();
    });

    it.each([
      ['a traversal in the user id', '../..'],
      ['a user id that is not a UUID', 'alice'],
    ])('%s', async (_label, userId) => {
      expect(
        await storage.read(userId, '33333333-3333-4333-8333-333333333333', 'jpg'),
      ).toBeNull();
    });

    it('an extension that is not one of the allowed ones', async () => {
      const stored = await storage.save(alice, bytes, 'jpg');

      // Even for a file that really is there: the extension decides the
      // content type it would be served as.
      expect(await storage.read(alice, stored.id, 'txt')).toBeNull();
      expect(await storage.read(alice, stored.id, 'svg')).toBeNull();
    });
  });

  describe('remove', () => {
    it('deletes the file', async () => {
      const stored = await storage.save(alice, bytes, 'jpg');

      await storage.remove(alice, stored.id, 'jpg');

      expect(await storage.read(alice, stored.id, 'jpg')).toBeNull();
      expect(await readdir(join(root, 'receipts', alice))).toEqual([]);
    });

    it("does not delete another user's file", async () => {
      const bobs = await storage.save(bob, bytes, 'jpg');

      await storage.remove(alice, bobs.id, 'jpg');

      expect(await storage.read(bob, bobs.id, 'jpg')).not.toBeNull();
    });

    it('is quiet about a file that was already gone', async () => {
      // A receipt deleted twice, or one whose file a cleanup job took first.
      await expect(
        storage.remove(alice, '33333333-3333-4333-8333-333333333333', 'jpg'),
      ).resolves.toBeUndefined();
    });

    it('refuses a traversal rather than deleting what it points at', async () => {
      await writeFile(join(root, 'secret.txt'), 'still here');

      await storage.remove(alice, '../../secret', 'txt');

      expect(await readdir(root)).toContain('secret.txt');
    });
  });
});
