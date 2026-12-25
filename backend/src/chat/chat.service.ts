import { Injectable, NotFoundException } from '@nestjs/common';
import { ChatMessage, ChatSession } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { buildPage, decodeCursor } from '../common/pagination/cursor';
import {
  PageQueryDto,
  PageResult,
  resolveLimit,
} from '../common/pagination/page.dto';
import {
  CreateSessionDto,
  SaveMessageDto,
  UpdateSessionDto,
} from './dto/chat.dto';

@Injectable()
export class ChatService {
  constructor(private readonly prisma: PrismaService) {}

  // --------------------------------------------------------- sessions ---

  /**
   * One page of sessions: pinned first, then newest.
   *
   * Two sort keys in one order is the thing Firestore could not do without an
   * index, so the app sorted each fetched page itself — which cannot be right
   * across a page boundary, since a pinned session on page two would sort
   * above an unpinned one on page one and never get the chance to.
   *
   * The cursor packs both keys: `isPinned` as '1' or '0', then the timestamp.
   */
  async sessionPage(
    userId: string,
    query: PageQueryDto,
  ): Promise<PageResult<ChatSession>> {
    const limit = resolveLimit(query.limit);
    const cursor = decodeCursor(query.cursor);

    let where = {};
    if (cursor) {
      const [pinnedFlag, updatedAt] = cursor.key.split(':');
      const isPinned = pinnedFlag === '1';
      const after = new Date(updatedAt);

      where = {
        OR: [
          // Still in the pinned block, further down it.
          ...(isPinned
            ? [
                {
                  isPinned: true,
                  OR: [
                    { updatedAt: { lt: after } },
                    { updatedAt: after, id: { lt: cursor.id } },
                  ],
                },
                // Past the pinned block entirely.
                { isPinned: false },
              ]
            : [
                {
                  isPinned: false,
                  OR: [
                    { updatedAt: { lt: after } },
                    { updatedAt: after, id: { lt: cursor.id } },
                  ],
                },
              ]),
        ],
      };
    }

    const rows = await this.prisma.chatSession.findMany({
      where: { userId, ...where },
      orderBy: [{ isPinned: 'desc' }, { updatedAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });

    return buildPage(rows, limit, (row) => ({
      key: `${row.isPinned ? '1' : '0'}:${row.updatedAt.toISOString()}`,
      id: row.id,
    }));
  }

  createSession(
    userId: string,
    dto: CreateSessionDto,
  ): Promise<ChatSession> {
    return this.prisma.chatSession.create({
      data: {
        id: dto.id,
        userId,
        title: dto.title.trim(),
        updatedAt: new Date(),
      },
    });
  }

  async updateSession(
    userId: string,
    id: string,
    dto: UpdateSessionDto,
  ): Promise<ChatSession> {
    await this.assertOwnsSession(userId, id);

    return this.prisma.chatSession.update({
      where: { id },
      data: {
        ...(dto.title !== undefined && { title: dto.title.trim() }),
        ...(dto.isPinned !== undefined && { isPinned: dto.isPinned }),
        // Renaming or pinning is not new activity, so `updatedAt` is left
        // alone: bumping it would reorder the list under the user.
      },
    });
  }

  async deleteSession(userId: string, id: string): Promise<void> {
    const deleted = await this.prisma.chatSession.deleteMany({
      where: { id, userId },
    });
    if (deleted.count === 0) throw new NotFoundException('Session not found');
  }

  // --------------------------------------------------------- messages ---

  /**
   * One page of a session's messages.
   *
   * The page walks backwards from the newest message — that is what "load
   * older" means — while the items inside it read oldest first, which is the
   * order they are displayed in.
   */
  async messagePage(
    userId: string,
    sessionId: string,
    query: PageQueryDto,
  ): Promise<PageResult<ChatMessage>> {
    await this.assertOwnsSession(userId, sessionId);

    const limit = resolveLimit(query.limit);
    const cursor = decodeCursor(query.cursor);

    const rows = await this.prisma.chatMessage.findMany({
      where: {
        sessionId,
        ...(cursor && {
          OR: [
            { createdAt: { lt: new Date(cursor.key) } },
            { createdAt: new Date(cursor.key), id: { lt: cursor.id } },
          ],
        }),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
    });

    const page = buildPage(rows, limit, (row) => ({
      key: row.createdAt.toISOString(),
      id: row.id,
    }));

    return { items: page.items.reverse(), nextCursor: page.nextCursor };
  }

  /**
   * Appends a message and marks the session as active.
   *
   * Both in one transaction: a message whose session still claims an older
   * `updatedAt` would sort below conversations that have not moved.
   */
  async saveMessage(
    userId: string,
    sessionId: string,
    dto: SaveMessageDto,
  ): Promise<ChatMessage> {
    await this.assertOwnsSession(userId, sessionId);

    const [message] = await this.prisma.$transaction([
      this.prisma.chatMessage.create({
        data: {
          id: dto.id,
          sessionId,
          role: dto.role,
          text: dto.text,
          createdAt: new Date(dto.createdAt),
        },
      }),
      this.prisma.chatSession.update({
        where: { id: sessionId },
        data: { updatedAt: new Date() },
      }),
    ]);

    return message;
  }

  private async assertOwnsSession(
    userId: string,
    sessionId: string,
  ): Promise<void> {
    const session = await this.prisma.chatSession.findFirst({
      where: { id: sessionId, userId },
      select: { id: true },
    });
    if (!session) throw new NotFoundException('Session not found');
  }
}
