import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../presentation/bloc/receipt/receipt_bloc.dart';
import '../../presentation/bloc/receipt/receipt_event.dart';
import '../../presentation/bloc/transaction_bloc.dart';
import '../../presentation/bloc/transaction_event.dart';
import '../../domain/entities/transaction.dart';
import '../widgets/feedback/app_toast.dart';

class ReceiptProcessHelper {
  static void processScanResult(BuildContext context, Map<String, dynamic> result) {
    if (result.isEmpty) return;

    // Show immediate feedback to user
    AppToast.loading(context, 'Processing your receipt...');

    if (kDebugMode) {
      debugPrint("ReceiptProcessHelper: Starting log flow for ${result['merchantName']}");
    }

    final receiptId = DateTime.now().millisecondsSinceEpoch.toString();
    final imagePath = result['imagePath'] as String;
    
    // Support both AI generator keys and fallback scanner keys
    final merchantName = (result['merchantName'] as String?)?.trim().isNotEmpty == true
        ? (result['merchantName'] as String)
        : 'Unknown Merchant';
    
    final rawAmount = result['amount'] ?? result['totalAmount'];
    final amount = (rawAmount as num?)?.toDouble() ?? 0.0;
    
    final category = (result['category'] as String?)?.trim().isNotEmpty == true
        ? (result['category'] as String)
        : 'other';
    
    final dateTime = (result['dateTime'] as DateTime?) ?? DateTime.now();

    // 1. Add to Receipt Bloc (Gallery). SaveReceiptRequested's handler
    // already reloads and re-emits the receipt list itself on success —
    // dispatching a separate GetReceiptsRequested here would just race it.
    context.read<ReceiptBloc>().add(
      SaveReceiptRequested(
        receiptId: receiptId,
        imagePath: imagePath,
        merchantName: merchantName,
        amount: amount,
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
          amount: amount,
          dateTime: dateTime,
          paymentMethod: 'Cash',
          isIncome: false,
          source: TransactionSource.receipt,
          receiptId: receiptId,
        ),
      ),
    );

    if (kDebugMode) {
      debugPrint("ReceiptProcessHelper: Successfully processed scan for $merchantName ($amount)");
    }
  }
}
