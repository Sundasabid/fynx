import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../presentation/bloc/receipt/receipt_bloc.dart';
import '../../presentation/bloc/receipt/receipt_event.dart';
import '../../presentation/bloc/transaction_bloc.dart';
import '../../presentation/bloc/transaction_event.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/entities/scanned_receipt.dart';
import '../widgets/feedback/app_toast.dart';
import 'package:uuid/uuid.dart';
import 'app_logger.dart';

class ReceiptProcessHelper {
  /// Saves a confirmed scan as a receipt and as a transaction.
  ///
  /// Takes the typed result the review screen produced rather than a map of
  /// loose keys. The map it used to take was read with three different
  /// spellings of every field and a default for each — so a key the server
  /// renamed would silently become "Unknown Merchant" and an amount of zero
  /// instead of failing where someone would notice (CLAUDE.md §5).
  static void processScanResult(BuildContext context, ScannedReceipt result) {
    // Show immediate feedback to user
    AppToast.loading(context, 'Processing your receipt...');

    // The merchant name is the user's own financial data, so only the fact
    // of the scan is logged, never the value (audit L9).
    AppLogger.debug('receipt', 'saving a confirmed scan');

    final receiptId = const Uuid().v4();
    final imagePath = result.imageReference;
    final merchantName = result.merchant;
    final amountMinor = result.amountMinor;
    final category = result.category;
    final dateTime = result.dateTime;

    // 1. Add to Receipt Bloc (Gallery). SaveReceiptRequested's handler
    // already reloads and re-emits the receipt list itself on success —
    // dispatching a separate GetReceiptsRequested here would just race it.
    context.read<ReceiptBloc>().add(
      SaveReceiptRequested(
        receiptId: receiptId,
        imagePath: imagePath,
        merchantName: merchantName,
        amountMinor: amountMinor,
        category: category,
        dateTime: dateTime,
      ),
    );

    // 2. Add to Transaction Bloc (History / Dashboard). AddTransactionRequested's
    // handler already reloads and re-emits the transaction list itself on
    // success (see TransactionBloc._onAddTransaction) — firing a second,
    // independent LoadTransactionsRequested here ran concurrently with that
    // internal reload. Whichever of the two finished last would "win" and
    // overwrite the bloc's state, so depending on network timing the stale
    // read could clobber the correct one and the Dashboard's Total Spend
    // would silently miss the new transaction. Don't dispatch a second reload.
    context.read<TransactionBloc>().add(
      AddTransactionRequested(
        TransactionEntity(
          id: 'tx_$receiptId',
          merchant: merchantName,
          category: category,
          amountMinor: amountMinor,
          dateTime: dateTime,
          paymentMethod: 'Cash',
          isIncome: false,
          source: TransactionSource.receipt,
          receiptId: receiptId,
        ),
      ),
    );

    AppLogger.debug('receipt', 'scan processed');
  }
}
