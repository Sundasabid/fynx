import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/scanned_receipt.dart';
import '../../../domain/repositories/receipt_repository.dart';
import '../../bloc/receipt/scan_receipt_cubit.dart';
import 'scan_receipt_view.dart';

/// Photograph a receipt, let the server read it, correct what it read.
///
/// Pops a [ScannedReceipt] once the user confirms, or nothing if they back
/// out: the caller decides what to do with it. Nothing is written here.
class ScanReceiptPage extends StatelessWidget {
  const ScanReceiptPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Scoped to this screen, because one scan belongs to one visit to it.
    return BlocProvider<ScanReceiptCubit>(
      create: (_) => ScanReceiptCubit(
        receiptRepository: context.read<ReceiptRepository>(),
      ),
      child: const ScanReceiptView(),
    );
  }
}
