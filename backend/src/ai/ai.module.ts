import { Module } from '@nestjs/common';
import { AiController } from './ai.controller';
import { AiService } from './ai.service';
import { AiContextService } from './ai-context.service';
import { AiValidationService } from './ai-validation.service';
import { GeminiClient } from './gemini.client';
import { ReceiptsModule } from '../receipts/receipts.module';

@Module({
  // For the stored receipt photo the extractor reads.
  imports: [ReceiptsModule],
  controllers: [AiController],
  providers: [AiService, AiContextService, AiValidationService, GeminiClient],
  exports: [AiValidationService],
})
export class AiModule {}
