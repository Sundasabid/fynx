import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { ForwardedSms } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { PageQueryDto, PageResult } from '../common/pagination/page.dto';
import { CreateForwardedSmsDto } from './dto/sms.dto';
import { SmsService } from './sms.service';

/** `ForwardedSmsRepository` in `lib/domain/repositories/`. */
@Controller('sms')
export class SmsController {
  constructor(private readonly sms: SmsService) {}

  @Get()
  page(
    @CurrentUser('id') userId: string,
    @Query() query: PageQueryDto,
  ): Promise<PageResult<ForwardedSms>> {
    return this.sms.page(userId, query);
  }

  /**
   * Saves one record. Writing the same id again replaces the caller's own
   * copy rather than failing, because a message held for approval is stored
   * once as `pendingApproval` and again as `parsed` (audit M14).
   */
  @Post()
  @HttpCode(HttpStatus.CREATED)
  save(
    @CurrentUser('id') userId: string,
    @Body() dto: CreateForwardedSmsDto,
  ): Promise<ForwardedSms> {
    return this.sms.save(userId, dto);
  }

  @Delete(':id')
  async remove(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.sms.remove(userId, id);
    return null;
  }
}
