import { Global, Module } from '@nestjs/common';
import { MailService } from './mail.service';

/**
 * Global because both the auth flows and, later, anything else that needs to
 * reach a user live in different modules, and a mailer is infrastructure
 * rather than a feature — the same reason `PrismaModule` is global.
 */
@Global()
@Module({
  providers: [MailService],
  exports: [MailService],
})
export class MailModule {}
