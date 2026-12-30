import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/forwarded_sms/forwarded_sms_bloc.dart';
import '../../bloc/forwarded_sms/forwarded_sms_event.dart';
import '../../bloc/forwarded_sms/forwarded_sms_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import 'widgets/sms_history_tile.dart';
import '../../../core/pagination/paginated_list_cubit.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/pagination/paginated_list_view.dart';
import '../../../app/di.dart';
import '../../../core/services/notification_service.dart';
import '../../../domain/entities/forwarded_sms.dart';
import '../../../domain/entities/transaction.dart';
import '../../../domain/repositories/forwarded_sms_repository.dart';
import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

class SmsHistoryPage extends StatefulWidget {
  const SmsHistoryPage({super.key});

  @override
  State<SmsHistoryPage> createState() => _SmsHistoryPageState();
}

class _SmsHistoryPageState extends State<SmsHistoryPage> {
  late final PaginatedListCubit<ForwardedSmsEntity> _records;

  @override
  void initState() {
    super.initState();
    // Twenty messages at a time instead of the whole collection (audit C1).
    _records = PaginatedListCubit<ForwardedSmsEntity>(
      fetch: context.read<ForwardedSmsRepository>().getForwardedSmsPage,
    )..loadFirstPage();
  }

  @override
  void dispose() {
    _records.close();
    super.dispose();
  }

  /// Logs a held transaction, and marks the record as logged.
  ///
  /// The same pair of answers the notification carries, for anyone who
  /// dismissed it. Nothing was written when the message was captured, so this
  /// is the first time the balance changes (audit M14).
  void _approve(ForwardedSmsEntity record) {
    final amountMinor = record.amountMinor;
    if (amountMinor == null || amountMinor <= 0) {
      AppToast.warning(context, 'That message has no amount to log.');
      return;
    }

    final transactionId = 'tx_${record.id}';
    context.read<TransactionBloc>().add(
      AddTransactionRequested(
        TransactionEntity(
          id: transactionId,
          merchant: record.merchantName ?? 'Unknown',
          category: record.category ?? 'Uncategorized',
          amountMinor: amountMinor,
          dateTime: record.dateTime,
          paymentMethod: 'Bank/SMS',
          isIncome: record.isIncome ?? false,
          source: TransactionSource.sms,
          smsRecordId: record.id,
        ),
      ),
    );
    context.read<ForwardedSmsBloc>().add(
      SaveForwardedSmsRequested(
        record.copyWith(
          status: ForwardedSmsStatus.parsed,
          transactionId: transactionId,
        ),
      ),
    );
    di<NotificationService>().cancelApprovalPrompt(record.id);
  }

  /// Drops a held record. No transaction was written, so there is nothing
  /// else to undo.
  void _delete(ForwardedSmsEntity record) {
    context.read<ForwardedSmsBloc>().add(DeleteForwardedSmsRequested(record));
    di<NotificationService>().cancelApprovalPrompt(record.id);
  }

  Future<void> _openAddPage() async {
    // No reload dispatched when this pops: AddSmsTransactionPage fires its
    // save without awaiting it, and the BlocListener below reloads the first
    // page when that save lands — so a reload here would race it.
    await context.push(Routes.addSms);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Forwarded SMS'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _records.refresh,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddPage,
        backgroundColor: AppColors.neon,
        tooltip: 'Paste a bank SMS',
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: SafeArea(
        // A save or delete happens in ForwardedSmsBloc; the history screen
        // just reloads its first page when one lands.
        child: BlocListener<ForwardedSmsBloc, ForwardedSmsState>(
          listener: (context, state) {
            if (state is ForwardedSmsSaved) _records.refresh();
            if (state is ForwardedSmsFailure) {
              AppToast.error(context, state.message);
            }
          },
          child: PaginatedListView<ForwardedSmsEntity>(
            cubit: _records,
            idOf: (record) => record.id,
            padding: const EdgeInsets.all(AppSpacing.md),
            emptyBuilder: (_) => const Padding(
              padding: EdgeInsets.all(AppSpacing.xxl),
              child: Center(
                child: Text(
                  'No SMS forwarded yet.\nTap the "+" button to paste a bank/wallet SMS and get started.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            itemBuilder: (context, record, _) => SmsHistoryTile(
              record: record,
              onApprove: _approve,
              onDelete: _delete,
            ),
          ),
        ),
      ),
    );
  }
}
