// Audit reference: AUDIT_REPORT.md — H29 (exporting a week of history fetched
// six months of it, and a failed export threw its own cause away), M9
// (304-line screen) and H8 (no widget test).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/export_service.dart';
import '../../../core/utils/local_dates.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_primary_button.dart';
import '../../../domain/repositories/transaction_repository.dart';
import '../../bloc/transaction/transaction_range_cubit.dart';
import '../../widgets/account_currency.dart';
import 'widgets/export_format_selector.dart';
import 'widgets/export_parts.dart';

export '../../../core/utils/export_service.dart'
    show ExportDataset, ExportFileFormat;

class ExportPage extends StatelessWidget {
  const ExportPage({super.key, this.initialDataset = ExportDataset.history});

  final ExportDataset initialDataset;

  @override
  Widget build(BuildContext context) {
    // Rows are fetched for the picked range when the user taps Export, and
    // dropped with this screen — the shared bloc no longer holds the whole
    // ledger for anyone to export (audit C1).
    return BlocProvider<TransactionRangeCubit>(
      create: (_) => TransactionRangeCubit(
        repository: context.read<TransactionRepository>(),
      ),
      child: ExportView(initialDataset: initialDataset),
    );
  }
}

/// The export form, under a [TransactionRangeCubit].
///
/// Public so a widget test can supply its own cubit.
class ExportView extends StatefulWidget {
  const ExportView({required this.initialDataset, super.key});

  final ExportDataset initialDataset;

  @override
  State<ExportView> createState() => _ExportViewState();
}

class _ExportViewState extends State<ExportView> {
  late ExportDataset _dataset;
  ExportFileFormat _format = ExportFileFormat.csv;
  late DateTime _rangeStart;
  late DateTime _rangeEnd;
  bool _exporting = false;

  /// How many months of history the analytics sheet charts.
  static const int _trendMonths = 6;

  @override
  void initState() {
    super.initState();
    _dataset = widget.initialDataset;
    final now = DateTime.now();
    _rangeStart = DateTime(now.year, now.month, 1);
    _rangeEnd = DateTime(now.year, now.month + 1, 0);
  }

  Future<void> _pickRange() async {
    final theme = Theme.of(context);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _rangeStart, end: _rangeEnd),
      builder: (context, child) => Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(primary: AppColors.neon),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _rangeStart = picked.start;
      _rangeEnd = picked.end;
    });
  }

  /// Exactly the window the chosen export needs, and nothing more.
  ///
  /// The analytics sheet charts six months of trends whatever range is
  /// picked, so for that one the fetch widens. A history export does not:
  /// asking for six months of someone's transactions to write out one week
  /// of them is the thing CLAUDE.md §1 exists to stop, and it used to do it
  /// for both (audit H29).
  DateTimeRange get _fetchWindow {
    if (_dataset == ExportDataset.history) {
      return DateTimeRange(start: _rangeStart, end: _rangeEnd);
    }
    final now = DateTime.now();
    final trendStart = DateTime(now.year, now.month - (_trendMonths - 1), 1);
    return DateTimeRange(
      start: _rangeStart.isBefore(trendStart) ? _rangeStart : trendStart,
      end: _rangeEnd.isAfter(now) ? _rangeEnd : now,
    );
  }

  Future<void> _export() async {
    // Read before the first await, while the context is still current.
    final currencyCode = context.currencyCodeOnce;
    final window = _fetchWindow;
    final cubit = context.read<TransactionRangeCubit>();

    setState(() => _exporting = true);
    try {
      await cubit.load(from: window.start, to: window.end);
      if (!mounted) return;

      final failureMessage = cubit.state.errorMessage;
      if (failureMessage != null) {
        AppToast.show(context, failureMessage, type: AppToastType.error);
        return;
      }

      await ExportService.exportAndShare(
        dataset: _dataset,
        format: _format,
        start: _rangeStart,
        end: _rangeEnd,
        allTransactions: cubit.state.transactions,
        currencyCode: currencyCode,
      );
    } catch (error) {
      // Logged as well as said. The cause used to be caught and dropped, so
      // an export that failed on every attempt left nothing to go on
      // (CLAUDE.md never-ignore 11).
      AppLogger.error(
        'export',
        'writing the ${_format.name} file failed',
        error,
      );
      if (mounted) {
        AppToast.show(
          context,
          'Export failed. Please try again.',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final range =
        '${LocalDates.format(_rangeStart, 'MMM d, yyyy')} — '
        '${LocalDates.format(_rangeEnd, 'MMM d, yyyy')}';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Export'), centerTitle: true),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            const ExportSectionLabel('WHAT TO EXPORT'),
            const SizedBox(height: AppSpacing.md),
            ExportDatasetOption(
              label: 'Transaction History',
              subtitle: 'Every transaction in the date range below',
              icon: Icons.receipt_long_rounded,
              selected: _dataset == ExportDataset.history,
              onTap: () => setState(() => _dataset = ExportDataset.history),
            ),
            const SizedBox(height: AppSpacing.md),
            ExportDatasetOption(
              label: 'Analytics Summary',
              subtitle: 'Category breakdown and monthly trends',
              icon: Icons.pie_chart_rounded,
              selected: _dataset == ExportDataset.analytics,
              onTap: () => setState(() => _dataset = ExportDataset.analytics),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const ExportSectionLabel('DATE RANGE'),
            const SizedBox(height: AppSpacing.md),
            ExportRangeField(label: range, onTap: _pickRange),
            const SizedBox(height: AppSpacing.xxl),
            const ExportSectionLabel('FORMAT'),
            const SizedBox(height: AppSpacing.md),
            ExportFormatSelector(
              value: _format,
              onChanged: (format) => setState(() => _format = format),
            ),
            const SizedBox(height: AppSpacing.xxxl),
            PennyPrimaryButton(
              text: 'Export',
              leadingIcon: Icons.ios_share_rounded,
              isLoading: _exporting,
              onPressed: _exporting ? null : _export,
            ),
          ],
        ),
      ),
    );
  }
}
