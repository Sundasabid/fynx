import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_FILTER, APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import * as Joi from 'joi';

import { PrismaModule } from './prisma/prisma.module';
import { AuthModule } from './auth/auth.module';
import { TransactionsModule } from './transactions/transactions.module';
import { BudgetsModule } from './budgets/budgets.module';
import { CategoriesModule } from './categories/categories.module';
import { ReceiptsModule } from './receipts/receipts.module';
import { VaultsModule } from './vaults/vaults.module';
import { DebtsModule } from './debts/debts.module';
import { SubscriptionsModule } from './subscriptions/subscriptions.module';
import { SmsModule } from './sms/sms.module';
import { CopilotModule } from './copilot/copilot.module';
import { CreditScoreModule } from './credit-score/credit-score.module';
import { ChatModule } from './chat/chat.module';
import { AiModule } from './ai/ai.module';
import { MailModule } from './mail/mail.module';

import { JwtAuthGuard } from './common/guards/jwt-auth.guard';
import { AllExceptionsFilter } from './common/filters/all-exceptions.filter';
import { ResponseInterceptor } from './common/interceptors/response.interceptor';
import { BigIntInterceptor } from './common/interceptors/bigint.interceptor';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      // Fail at startup, not at the first request that needs a missing value:
      // a server running without a JWT secret is worse than one that refuses
      // to start.
      validationSchema: Joi.object({
        DATABASE_URL: Joi.string().uri({ scheme: ['postgresql', 'postgres'] }).required(),

        // Read by the Prisma CLI, not by Nest: the unpooled endpoint that
        // migrations run against. Validated here so a typo is caught at
        // boot rather than at the next deploy.
        DIRECT_URL: Joi.string()
          .uri({ scheme: ['postgresql', 'postgres'] })
          .allow('')
          .default(''),
        JWT_ACCESS_SECRET: Joi.string().min(32).required(),
        JWT_REFRESH_SECRET: Joi.string().min(32).required(),
        JWT_ACCESS_TTL: Joi.string().default('15m'),
        JWT_REFRESH_TTL: Joi.string().default('30d'),
        GEMINI_API_KEY: Joi.string().allow('').default(''),

        // Empty is allowed, and means "print the link to the console": a
        // developer can walk sign-up and password reset end to end without
        // an SMTP account. MailService refuses that transport in production.
        SMTP_URL: Joi.string().allow('').default(''),
        MAIL_FROM: Joi.string().email().default('no-reply@fynx.app'),
        PUBLIC_APP_URL: Joi.string()
          .uri({ scheme: ['http', 'https'] })
          .default('http://localhost:3000'),

        // Where receipt photos are written. A volume in a container; a
        // relative folder on a laptop.
        STORAGE_DIR: Joi.string().default('./storage'),
        PORT: Joi.number().default(3000),
        NODE_ENV: Joi.string()
          .valid('development', 'test', 'production')
          .default('development'),
      }),
    }),

    ThrottlerModule.forRoot([{ name: 'default', ttl: 60_000, limit: 120 }]),

    PrismaModule,
    MailModule,

    AuthModule,
    TransactionsModule,
    BudgetsModule,
    CategoriesModule,
    ReceiptsModule,
    VaultsModule,
    DebtsModule,
    SubscriptionsModule,
    SmsModule,
    CopilotModule,
    CreditScoreModule,
    ChatModule,
    AiModule,
  ],
  providers: [
    // Protected by default: a new route has to opt out with @Public(), rather
    // than having to remember to opt in. An endpoint left unauthenticated by
    // omission is exactly what audit H1 found.
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: ThrottlerGuard },

    // Interceptors run bottom-up on the way out, so BigInt conversion happens
    // before the envelope is built and the envelope is what ships.
    { provide: APP_INTERCEPTOR, useClass: ResponseInterceptor },
    { provide: APP_INTERCEPTOR, useClass: BigIntInterceptor },

    { provide: APP_FILTER, useClass: AllExceptionsFilter },
  ],
})
export class AppModule {}
