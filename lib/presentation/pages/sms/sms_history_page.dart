import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../bloc/forwarded_sms/forwarded_sms_bloc.dart';
import '../../bloc/forwarded_sms/forwarded_sms_state.dart';
import '../../../core/pagination/paginated_list_cubit.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/pagination/paginated_list_view.dart';
import '../../../domain/entities/forwarded_sms.dart';
import '../../../domain/repositories/forwarded_sms_repository.dart';
import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/core/money/money.dart';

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
            itemBuilder: (context, record, _) =>
                _SmsHistoryTile(record: record),
          ),
        ),
      ),
    );
  }
}

class _SmsHistoryTile extends StatelessWidget {
  final ForwardedSmsEntity record;
  const _SmsHistoryTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final isFailed = record.status == ForwardedSmsStatus.failed;
    final isNotTx = record.status == ForwardedSmsStatus.notTransaction;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: ListTile(
        leading: Icon(
          isFailed
              ? Icons.error_outline_rounded
              : isNotTx
              ? Icons.info_outline_rounded
              : Icons.check_circle_outline_rounded,
          color: isFailed
              ? AppColors.danger
              : isNotTx
              ? AppColors.warning
              : AppColors.neon,
        ),
        title: Text(record.merchantName ?? 'Not a transaction'),
        subtitle: Text(
          record.rawText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (record.amountMinor != null)
              Text(
                '${record.isIncome == true ? '+' : '-'} '
                '${Money.format(record.amountMinor!)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: record.isIncome == true
                      ? AppColors.neon
                      : AppColors.danger,
                ),
              ),
            Text(
              DateFormat('dd MMM').format(record.dateTime),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
