import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../bloc/forwarded_sms/forwarded_sms_bloc.dart';
import '../../bloc/forwarded_sms/forwarded_sms_event.dart';
import '../../bloc/forwarded_sms/forwarded_sms_state.dart';
import '../../../domain/entities/forwarded_sms.dart';
import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import 'add_sms_transaction_page.dart';

class SmsHistoryPage extends StatefulWidget {
  const SmsHistoryPage({super.key});

  @override
  State<SmsHistoryPage> createState() => _SmsHistoryPageState();
}

class _SmsHistoryPageState extends State<SmsHistoryPage> {
  @override
  void initState() {
    super.initState();
    context.read<ForwardedSmsBloc>().add(GetForwardedSmsRequested());
  }

  Future<void> _openAddPage() async {
    // Don't re-dispatch GetForwardedSmsRequested here once the push
    // resolves: SaveForwardedSmsRequested's handler (see
    // ForwardedSmsBloc._onSaveForwardedSms) already reloads and re-emits the
    // list itself on success. AddSmsTransactionPage pops immediately after
    // firing that save (without awaiting it), so a reload dispatched here
    // would run concurrently with — and can race — the bloc's own internal
    // reload, same class of bug as the receipt/SMS transaction total-spend
    // issue.
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AddSmsTransactionPage()),
    );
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
            onPressed: () =>
                context.read<ForwardedSmsBloc>().add(GetForwardedSmsRequested()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddPage,
        backgroundColor: AppColors.neon,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: SafeArea(
        child: BlocBuilder<ForwardedSmsBloc, ForwardedSmsState>(
          builder: (context, state) {
            if (state is ForwardedSmsLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is ForwardedSmsFailure) {
              return Center(child: Text('Error: ${state.message}'));
            }
            if (state is ForwardedSmsLoaded) {
              if (state.records.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.xxl),
                    child: Text(
                      'No SMS forwarded yet.\nTap the "+" button to paste a bank/wallet SMS and get started.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async {
                  context.read<ForwardedSmsBloc>().add(GetForwardedSmsRequested());
                },
                child: ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: state.records.length,
                  itemBuilder: (context, i) => _SmsHistoryTile(record: state.records[i]),
                ),
              );
            }
            return const SizedBox.shrink();
          },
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
            if (record.amount != null)
              Text(
                '${record.isIncome == true ? '+' : '-'} ${record.amount!.round()}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: record.isIncome == true ? AppColors.neon : AppColors.danger,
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
