import { Module } from '@nestjs/common';
import { ReceiptsController } from './receipts.controller';
import { ReceiptsService } from './receipts.service';
import { ReceiptStorageService } from './receipt-storage.service';

@Module({
  controllers: [ReceiptsController],
  providers: [ReceiptsService, ReceiptStorageService],
  // AiModule reads a stored photo to hand to the model, which is the only
  // thing outside this module that needs to.
  exports: [ReceiptsService],
})
export class ReceiptsModule {}
