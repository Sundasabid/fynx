import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_FILTER, APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { envSchema } from './config/env.schema';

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
import { HealthModule } from './health/health.module';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      // Fail at startup, not at the first request that needs a missing value:
      // a server running without a JWT secret is worse than one that refuses
      // to start.
      validationSchema: envSchema,
    }),

    ThrottlerModule.forRoot([{ name: 'default', ttl: 60_000, limit: 120 }]),

    PrismaModule,
    MailModule,
    HealthModule,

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
