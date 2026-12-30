import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/repositories/receipt_repository.dart';
import '../../bloc/receipt/receipt_detail_cubit.dart';
import 'widgets/receipt_detail_view.dart';

/// The receipt detail route, reached as `/receipts/:id`.
///
/// It takes the id and loads the receipt itself, rather than being handed the
/// entity by whoever opened it, so the route works as a deep link
/// (CLAUDE.md §11).
class ReceiptDetailPage extends StatelessWidget {
  const ReceiptDetailPage({super.key, required this.receiptId});

  final String receiptId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      // The repository comes from the tree, not from get_it, so a widget
      // test can hand this screen a fake without a DI container.
      create: (_) => ReceiptDetailCubit(
        receiptRepository: context.read<ReceiptRepository>(),
        receiptId: receiptId,
      )..load(),
      child: const ReceiptDetailScreen(),
    );
  }
}

/// The four states of a receipt read: loading, the receipt, gone, failed.
///
/// Public so a widget test can drive it with a cubit of its own, without a
/// route or a DI container.
class ReceiptDetailScreen extends StatelessWidget {
  const ReceiptDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReceiptDetailCubit, ReceiptDetailState>(
      builder: (context, state) {
        if (state.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final receipt = state.receipt;
        if (receipt != null) return ReceiptDetailView(receipt: receipt);

        return _ReceiptUnavailable(
          message: state.errorMessage ?? 'That receipt is no longer here.',
          // Retrying a receipt that is not there cannot help, so the button
          // is only offered where it can (CLAUDE.md §3: every state is
          // handled, and handled honestly).
          onRetry: state.isMissing
              ? null
              : () => context.read<ReceiptDetailCubit>().load(),
        );
      },
    );
  }
}

class _ReceiptUnavailable extends StatelessWidget {
  const _ReceiptUnavailable({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.receipt_long_rounded,
                size: 48,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                TextButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
