import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth.controller';
import { AuthPagesController } from './auth-pages.controller';
import { AuthService } from './auth.service';
import { TokensService } from './tokens.service';

@Module({
  // `global: true` so the app-wide JwtAuthGuard, which is registered in
  // AppModule, can be constructed at all. No secret is configured here: each
  // sign and verify call passes its own, because access and refresh tokens
  // are signed with different keys.
  imports: [JwtModule.register({ global: true })],
  controllers: [AuthController, AuthPagesController],
  providers: [AuthService, TokensService],
  exports: [TokensService],
})
export class AuthModule {}
