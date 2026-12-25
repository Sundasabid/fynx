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
} from '@nestjs/common';
import { Vault } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { VaultsService } from './vaults.service';
import { CreateVaultDto, UpdateVaultDto } from './dto/vault.dto';

/** `VaultRepository` in `lib/domain/repositories/`. */
@Controller('vaults')
export class VaultsController {
  constructor(private readonly vaults: VaultsService) {}

  @Get()
  list(@CurrentUser('id') userId: string): Promise<Vault[]> {
    return this.vaults.list(userId);
  }

  @Post()
  @HttpCode(HttpStatus.CREATED)
  create(
    @CurrentUser('id') userId: string,
    @Body() dto: CreateVaultDto,
  ): Promise<Vault> {
    return this.vaults.create(userId, dto);
  }

  @Patch(':id')
  update(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
    @Body() dto: UpdateVaultDto,
  ): Promise<Vault> {
    return this.vaults.update(userId, id, dto);
  }

  @Delete(':id')
  async remove(
    @CurrentUser('id') userId: string,
    @Param('id', new ParseUUIDPipe({ version: '4' })) id: string,
  ): Promise<null> {
    await this.vaults.remove(userId, id);
    return null;
  }
}
