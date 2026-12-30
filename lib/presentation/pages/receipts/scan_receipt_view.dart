import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/money/money.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/forms/category_picker.dart';
import '../../../domain/entities/scanned_receipt.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_event.dart';
import '../../bloc/category/category_state.dart';
import '../../bloc/receipt/scan_receipt_cubit.dart';
import '../../bloc/receipt/scan_receipt_state.dart';
import 'widgets/scan_review_form.dart';
import 'widgets/scan_stage_views.dart';

/// The scanner's body, under the page that owns its cubit.
///
/// Public so a widget test can put each of the four stages on screen without
/// a camera: the page above builds the real [ScanReceiptCubit] from the
/// repository, which is the one thing a test cannot drive.
class ScanReceiptView extends StatefulWidget {
  const ScanReceiptView({super.key});

  @override
  State<ScanReceiptView> createState() => _ScanReceiptViewState();
}

class _ScanReceiptViewState extends State<ScanReceiptView> {
  /// The reading, as the user may have edited it. The scan itself lives in
  /// the cubit; these four are form state, which is the screen's own.
  final _merchantController = TextEditingController();
  final _amountController = TextEditingController();
  String? _selectedCategory;
  DateTime _date = DateTime.now();

  /// Where the server stored the photo. This, not the camera's path on the
  /// phone, is what goes on the saved receipt: a device path survives neither
  /// a reinstall nor a new phone (audit H10).
  String? _imageReference;

  @override
  void initState() {
    super.initState();
    // The listener below catches a scan as it lands. This catches one that
    // landed already: the view can be rebuilt over a cubit whose state is
    // review, and an empty form over a stored photo would be worse than no
    // form at all.
    final scanned = context.read<ScanReceiptCubit>().state.scanned;
    if (scanned != null) _seedFrom(scanned, notify: false);
  }

  @override
  void dispose() {
    _merchantController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  /// Fills the form from a scan.
  ///
  /// [notify] is false from `initState`, where a `setState` is both illegal
  /// and pointless: the build that follows reads these fields anyway.
  void _seedFrom(ScannedReceipt scanned, {bool notify = true}) {
    _imageReference = scanned.imageReference;
    _merchantController.text = scanned.merchant;
    _amountController.text = Money.toInput(scanned.amountMinor);
    // The server already matched the category against this user's own list,
    // so it is one of the chips; the fallback is for an older receipt whose
    // category has since been deleted.
    _selectedCategory = scanned.category.isEmpty ? null : scanned.category;
    _date = scanned.dateTime;
    if (notify) setState(() {});
  }

  void _confirm() {
    final amountMinor = Money.tryParse(_amountController.text);
    final merchant = _merchantController.text.trim();
    final reference = _imageReference;

    // Confirm is only reachable once the photo is stored, but the amount is
    // editable and an empty or nonsense one must not travel as a zero.
    if (amountMinor == null || amountMinor <= 0 || reference == null) {
      AppToast.warning(context, 'Please enter a valid amount.');
      return;
    }
    if (merchant.isEmpty) {
      AppToast.warning(context, 'Please enter who you paid.');
      return;
    }
    final category = _selectedCategory;
    if (category == null || category.isEmpty) {
      AppToast.warning(context, 'Please pick a category.');
      return;
    }

    Navigator.of(context).pop(
      ScannedReceipt(
        imageReference: reference,
        merchant: merchant,
        category: category,
        amountMinor: amountMinor,
        dateTime: _date,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ScanReceiptCubit, ScanReceiptState>(
      listenWhen: (previous, current) =>
          current.scanned != null && current.scanned != previous.scanned,
      listener: (context, state) => _seedFrom(state.scanned!),
      builder: (context, state) {
        final scan = context.read<ScanReceiptCubit>().scan;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              state.stage == ScanStage.review ? 'REVIEW SCAN' : 'SCAN RECEIPT',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            centerTitle: true,
            leading: IconButton(
              tooltip: 'Close the scanner',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: switch (state.stage) {
              ScanStage.idle => ScanIdleView(onScan: scan),
              ScanStage.working => const ScanProcessingView(),
              ScanStage.failed => ScanErrorView(
                message: state.errorMessage,
                onRetry: scan,
              ),
              ScanStage.review => _ReviewStage(
                state: state,
                merchantController: _merchantController,
                amountController: _amountController,
                selectedCategory: _selectedCategory,
                onCategoryChanged: (name) =>
                    setState(() => _selectedCategory = name),
                date: _date,
                onDateChanged: (picked) => setState(() => _date = picked),
                onConfirm: _confirm,
                onRescan: scan,
              ),
            },
          ),
        );
      },
    );
  }
}

/// The review stage, with the user's categories read in around it.
///
/// Its own widget so that a category list arriving, or failing, rebuilds the
/// chips and nothing else.
class _ReviewStage extends StatelessWidget {
  const _ReviewStage({
    required this.state,
    required this.merchantController,
    required this.amountController,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.date,
    required this.onDateChanged,
    required this.onConfirm,
    required this.onRescan,
  });

  final ScanReceiptState state;
  final TextEditingController merchantController;
  final TextEditingController amountController;
  final String? selectedCategory;
  final ValueChanged<String> onCategoryChanged;
  final DateTime date;
  final ValueChanged<DateTime> onDateChanged;
  final VoidCallback onConfirm;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CategoryBloc, CategoryState>(
      builder: (context, categories) => ScanReviewForm(
        localImagePath: state.localImagePath,
        merchantController: merchantController,
        amountController: amountController,
        categoryNames: [for (final c in categories.categories) c.name],
        categoryStatus: switch (categories.status) {
          CategoryStatus.error => CategoryPickerStatus.failed,
          CategoryStatus.loaded => CategoryPickerStatus.ready,
          _ => CategoryPickerStatus.loading,
        },
        categoryError: categories.errorMessage,
        onCategoryRetry: () =>
            context.read<CategoryBloc>().add(LoadCategoriesRequested()),
        selectedCategory: selectedCategory,
        onCategoryChanged: onCategoryChanged,
        date: date,
        onDateChanged: onDateChanged,
        onConfirm: onConfirm,
        onRescan: onRescan,
      ),
    );
  }
}
