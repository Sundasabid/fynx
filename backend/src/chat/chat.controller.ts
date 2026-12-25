import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ChatMessage, ChatSession } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { PageQueryDto, PageResult } from '../common/pagination/page.dto';
import { ChatService } from './chat.service';
import {
  CreateSessionDto,
  SaveMessageDto,
  UpdateSessionDto,
} from './dto/chat.dto';

/** `ChatRepository`'s storage half; the AI half lives in `AiController`. */
@Controller('chat/sessions')
export class ChatController {
  constructor(private readonly chat: ChatService) {}

  @Get()
  sessionPage(
    @CurrentUser('id') userId: string,
    @Query() query: PageQueryDto,
  ): Promise<PageResult<ChatSession>> {
    return this.chat.sessionPage(userId, query);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  createSession(
    @CurrentUser('id') userId: string,
    @Body() dto: CreateSessionDto,
  ): Promise<ChatSession> {
    return this.chat.createSession(userId, dto);
  }

  @Patch(':id')
  updateSession(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
    @Body() dto: UpdateSessionDto,
  ): Promise<ChatSession> {
    return this.chat.updateSession(userId, id, dto);
  }

  @Delete(':id')
  async deleteSession(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.chat.deleteSession(userId, id);
    return null;
  }

  @Get(':id/messages')
  messagePage(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
    @Query() query: PageQueryDto,
  ): Promise<PageResult<ChatMessage>> {
    return this.chat.messagePage(userId, id, query);
  }

  @Post(':id/messages')
  @HttpCode(HttpStatus.CREATED)
  saveMessage(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
    @Body() dto: SaveMessageDto,
  ): Promise<ChatMessage> {
    return this.chat.saveMessage(userId, id, dto);
  }
}
