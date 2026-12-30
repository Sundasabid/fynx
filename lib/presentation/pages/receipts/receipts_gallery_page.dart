import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/pagination/paginated_list_cubit.dart';
import '../../../core/utils/receipt_process_helper.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/pagination/paginated_list_view.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/receipt.dart';
import '../../../domain/entities/scanned_receipt.dart';
import '../../../domain/repositories/receipt_repository.dart';
import '../../bloc/receipt/receipt_bloc.dart';
import '../../bloc/receipt/receipt_state.dart';
import 'widgets/gallery_placeholders.dart';
import 'widgets/gallery_stats.dart';
import 'widgets/receipt_card.dart';

class ReceiptsGalleryPage extends StatefulWidget {
  const ReceiptsGalleryPage({super.key});

  @override
  State<ReceiptsGalleryPage> createState() => _ReceiptsGalleryPageState();
}

class _ReceiptsGalleryPageState extends State<ReceiptsGalleryPage> {
  late final PaginatedListCubit<ReceiptEntity> _receipts;

  @override
  void initState() {
    super.initState();
    // Twenty receipts at a time instead of the whole collection (audit C1).
    _receipts = PaginatedListCubit<ReceiptEntity>(
      fetch: context.read<ReceiptRepository>().getReceiptPage,
    )..loadFirstPage();
  }

  @override
  void dispose() {
    _receipts.close();
    super.dispose();
  }

  Future<void> _openScanner() async {
    final result = await context.push<ScannedReceipt>(Routes.scanReceipt);
    if (result != null && mounted) {
      ReceiptProcessHelper.processScanResult(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = isDark ? Colors.white : AppColors.textOnLight;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: const PennyBackButton(),
        title: Text(
          'Receipts',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
            color: onSurface,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _receipts.refresh,
            icon: Icon(Icons.refresh_rounded, color: onSurface),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'receipt_gallery_fab',
        backgroundColor: AppColors.neon,
        foregroundColor: Colors.white,
        onPressed: _openScanner,
        label: const Text(
          'Scan Receipt',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        icon: const Icon(Icons.document_scanner_rounded),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      body: SafeArea(
        // A save or delete happens in ReceiptBloc; the gallery just reloads
        // its first page when one lands.
        child: BlocListener<ReceiptBloc, ReceiptState>(
          listener: (context, state) {
            if (state is ReceiptSaved) _receipts.refresh();
            if (state is ReceiptFailure) AppToast.error(context, state.message);
          },
          child: PaginatedListView<ReceiptEntity>(
            cubit: _receipts,
            idOf: (receipt) => receipt.id,
            firstPageLoadingBuilder: (_) => const GalleryLoadingGrid(),
            emptyBuilder: (_) => GalleryEmpty(onScan: _openScanner),
            header: _GalleryHeader(cubit: _receipts),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: ReceiptCard.tileAspectRatio(context),
            ),
            itemBuilder: (context, receipt, _) => ReceiptCard(
              receipt: receipt,
              // By id: the detail screen loads the receipt itself, so the
              // route works as a deep link (CLAUDE.md §11).
              onTap: () => context.push(Routes.receipt(receipt.id)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Totals the receipts loaded so far, and says that is what they are.
class _GalleryHeader extends StatelessWidget {
  const _GalleryHeader({required this.cubit});

  final PaginatedListCubit<ReceiptEntity> cubit;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<
      PaginatedListCubit<ReceiptEntity>,
      PaginatedListState<ReceiptEntity>
    >(
      bloc: cubit,
      builder: (context, state) {
        if (state.items.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: GalleryStats(
            count: state.items.length,
            totalMinor: state.items.fold<int>(
              0,
              (total, r) => total + r.amountMinor,
            ),
            hasMore: state.hasNextPage,
          ),
        );
      },
    );
  }
}
