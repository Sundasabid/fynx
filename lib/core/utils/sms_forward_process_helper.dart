import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../presentation/bloc/forwarded_sms/forwarded_sms_bloc.dart';
import '../../presentation/bloc/forwarded_sms/forwarded_sms_event.dart';
import '../../presentation/bloc/transaction_bloc.dart';
import '../../presentation/bloc/transaction_event.dart';
import '../../domain/entities/forwarded_sms.dart';
import '../../domain/entities/transaction.dart';

class SmsForwardProcessHelper {
  /// Saves the reviewed/confirmed parsed SMS as both a forwarded-SMS record
  /// (for history) and a transaction (for budgets/history/dashboard).
  static void confirmAndSave(
    BuildContext context, {
    required String rawText,
    required String merchantName,
    required int amountMinor,
    required String category,
    required bool isIncome,
    required DateTime dateTime,
  }) {
    final recordId = const Uuid().v4();
    final transactionId = 'tx_$recordId';

    context.read<ForwardedSmsBloc>().add(
      SaveForwardedSmsRequested(
        ForwardedSmsEntity(
          id: recordId,
          rawText: rawText,
          status: ForwardedSmsStatus.parsed,
          merchantName: merchantName,
          amountMinor: amountMinor,
          category: category,
          isIncome: isIncome,
          dateTime: dateTime,
          transactionId: transactionId,
        ),
      ),
    );

    // AddTransactionRequested's handler already reloads and re-emits the
    // transaction list itself on success (see
    // TransactionBloc._onAddTransaction) — a separate LoadTransactionsRequested
    // dispatched here would run concurrently with that internal reload and
    // could race it, silently leaving the Dashboard's Total Spend without
    // this transaction depending on network timing. Don't dispatch a second
    // reload (same fix as receipt_process_helper.dart).
    context.read<TransactionBloc>().add(
      AddTransactionRequested(
        TransactionEntity(
          id: transactionId,
          merchant: merchantName,
          category: category,
          amountMinor: amountMinor,
          dateTime: dateTime,
          paymentMethod: 'Bank/SMS',
          isIncome: isIncome,
          source: TransactionSource.sms,
          smsRecordId: recordId,
        ),
      ),
    );
  }
}
