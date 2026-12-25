import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { randomUUID } from 'node:crypto';
import { TYPE_BY_EXTENSION } from './receipt-images';

/**
 * Where receipt photos live.
 *
 * Local disk, under `STORAGE_DIR`. This is the whole of the storage backend,
 * and it is enough: one server, one volume, photos that are only ever read
 * by the person who uploaded them. Swapping it for S3 later means replacing
 * this class — the controller, the URL shape and the app all stay as they
 * are, which is why the file reads and writes are behind these four methods
 * rather than inline in the service.
 *
 * **A path from a request is never joined onto the storage root.** Every
 * segment is either the authenticated user's id or an id this class
 * generated, and `read` rejects anything that is not a plain UUID before it
 * touches the filesystem. That is what keeps `../../etc/passwd` from being a
 * valid image id.
 *
 * The user's id is a directory, which makes ownership structural: a request
 * can only ever name a file inside its own caller's folder, so there is no
 * ownership check to forget.
 */
@Injectable()
export class ReceiptStorageService {
  private readonly logger = new Logger(ReceiptStorageService.name);

  /** Only this shape is ever used as a path segment. */
  private static readonly UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

  private static readonly EXTENSION = /^[a-z0-9]{2,5}$/;

  constructor(private readonly config: ConfigService) {}

  private get root(): string {
    return resolve(this.config.get<string>('STORAGE_DIR') ?? './storage');
  }

  /**
   * Stores the bytes and returns the id to put on the receipt.
   *
   * The extension comes from sniffing the bytes, never from the upload's
   * filename: a client-supplied name is the other way files end up stored
   * as something they are not.
   */
  async save(
    userId: string,
    bytes: Buffer,
    extension: string,
  ): Promise<StoredImage> {
    const id = randomUUID();
    const directory = join(this.root, 'receipts', userId);

    await mkdir(directory, { recursive: true });
    await writeFile(join(directory, `${id}.${extension}`), bytes, {
      // Readable by the server's own user and nobody else on the box.
      mode: 0o600,
    });

    return { id, extension };
  }

  /**
   * Reads one of this user's images back.
   *
   * Returns null for anything missing, which the caller turns into a 404 —
   * including an id belonging to somebody else, because such an id is simply
   * not present in this user's directory.
   */
  async read(
    userId: string,
    id: string,
    extension: string,
  ): Promise<StoredImageBytes | null> {
    if (
      !ReceiptStorageService.UUID.test(userId) ||
      !ReceiptStorageService.UUID.test(id) ||
      !ReceiptStorageService.EXTENSION.test(extension)
    ) {
      // Not an error worth a 400: a malformed id and a missing file are the
      // same answer to the caller, and distinguishing them says more than it
      // needs to.
      return null;
    }

    const mimeType = TYPE_BY_EXTENSION.get(extension);
    if (!mimeType) return null;

    try {
      const bytes = await readFile(
        join(this.root, 'receipts', userId, `${id}.${extension}`),
      );
      return { bytes, mimeType };
    } catch {
      return null;
    }
  }

  /**
   * Deletes one image, if it is there.
   *
   * Best effort on purpose: a receipt row has already gone by the time this
   * runs, and failing the delete would leave the user looking at a receipt
   * they asked to remove. A file left behind is a cleanup job's problem, not
   * a user's.
   */
  async remove(userId: string, id: string, extension: string): Promise<void> {
    if (
      !ReceiptStorageService.UUID.test(userId) ||
      !ReceiptStorageService.UUID.test(id) ||
      !ReceiptStorageService.EXTENSION.test(extension)
    ) {
      return;
    }

    try {
      await rm(join(this.root, 'receipts', userId, `${id}.${extension}`), {
        force: true,
      });
    } catch (error) {
      this.logger.warn(
        `A receipt image could not be deleted: ${
          error instanceof Error ? error.name : 'unknown error'
        }`,
      );
    }
  }
}

export interface StoredImage {
  id: string;
  extension: string;
}

export interface StoredImageBytes {
  bytes: Buffer;
  mimeType: string;
}

/**
 * The reference stored on a receipt, and the only format the app and the
 * server agree on: `receipts/images/<uuid>.<ext>`.
 *
 * A relative reference rather than an absolute URL, so moving the server to
 * another host does not invalidate every receipt already saved.
 */
export function imageReference(stored: StoredImage): string {
  return `receipts/images/${stored.id}.${stored.extension}`;
}

/** Splits a stored reference back into its parts, or null if it is not one. */
export function parseImageReference(
  reference: string,
): StoredImage | null {
  const match = /^receipts\/images\/([^/.]+)\.([a-z0-9]{2,5})$/i.exec(
    reference,
  );
  return match ? { id: match[1], extension: match[2] } : null;
}
