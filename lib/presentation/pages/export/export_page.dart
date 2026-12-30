import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../config/themes/theme_surfaces.dart';
import '../../../core/utils/export_service.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_primary_button.dart';
import '../../../domain/repositories/transaction_repository.dart';
import '../../bloc/transaction/transaction_range_cubit.dart';

import 'widgets/export_format_selector.dart';
import '../../widgets/account_currency.dart';

export '../../../core/utils/export_service.dart'
    show ExportDataset, ExportFileFormat;

class ExportPage extends StatelessWidget {
  final ExportDataset initialDataset;

  const ExportPage({super.key, this.initialDataset = ExportDataset.history});

  @override
  Widget build(BuildContext context) {
    // Rows are fetched for the picked range when the user taps Export, and
    // dropped with this screen — the shared bloc no longer holds the whole
    // ledger for anyone to export (audit C1).
    return BlocProvider<TransactionRangeCubit>(
      create: (_) => TransactionRangeCubit(
        repository: context.read<TransactionRepository>(),
      ),
      child: _ExportView(initialDataset: initialDataset),
    );
  }
}

class _ExportView extends StatefulWidget {
  const _ExportView({required this.initialDataset});

  final ExportDataset initialDataset;

  @override
  State<_ExportView> createState() => _ExportViewState();
}

class _ExportViewState extends State<_ExportView> {
  late ExportDataset _dataset;
  ExportFileFormat _format = ExportFileFormat.csv;
  late DateTime _rangeStart;
  late DateTime _rangeEnd;
  bool _exporting = false;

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
    if (picked != null) {
      setState(() {
        _rangeStart = picked.start;
        _rangeEnd = picked.end;
      });
    }
  }

  Future<void> _export() async {
    // Read before the first await, while the context is still current.
    final currencyCode = context.currencyCodeOnce;
    setState(() => _exporting = true);
    try {
      // The analytics sheet also charts the last six months, so the fetch
      // covers whichever of the two windows starts earlier — and nothing more.
      final now = DateTime.now();
      final trendStart = DateTime(now.year, now.month - 5, 1);
      final cubit = context.read<TransactionRangeCubit>();
      await cubit.load(
        from: _rangeStart.isBefore(trendStart) ? _rangeStart : trendStart,
        to: _rangeEnd.isAfter(now) ? _rangeEnd : now,
      );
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
    final theme = Theme.of(context);
    final formatter = DateFormat('MMM d, yyyy');

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Export'), centerTitle: true),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            _sectionLabel('WHAT TO EXPORT'),
            const SizedBox(height: AppSpacing.md),
            _DatasetOption(
              label: 'Transaction History',
              subtitle: 'Every transaction in the date range below',
              icon: Icons.receipt_long_rounded,
              selected: _dataset == ExportDataset.history,
              onTap: () => setState(() => _dataset = ExportDataset.history),
            ),
            const SizedBox(height: AppSpacing.md),
            _DatasetOption(
              label: 'Analytics Summary',
              subtitle: 'Category breakdown and monthly trends',
              icon: Icons.pie_chart_rounded,
              selected: _dataset == ExportDataset.analytics,
              onTap: () => setState(() => _dataset = ExportDataset.analytics),
            ),
            const SizedBox(height: AppSpacing.xxl),
            _sectionLabel('DATE RANGE'),
            const SizedBox(height: AppSpacing.md),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: _pickRange,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.lg,
                ),
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark
                      ? AppColors.darkSurface2
                      : AppColors.lightSurface2,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: theme.brightness == Brightness.dark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: AppIconSize.sm,
                      color: AppColors.neon,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        '${formatter.format(_rangeStart)} — ${formatter.format(_rangeEnd)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: AppIconSize.sm,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            _sectionLabel('FORMAT'),
            const SizedBox(height: AppSpacing.md),
            ExportFormatSelector(
              value: _format,
              onChanged: (f) => setState(() => _format = f),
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

  Widget _sectionLabel(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.2,
      color: AppColors.neon,
    ),
  );
}

class _DatasetOption extends StatelessWidget {
  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _DatasetOption({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.neon : (theme.dividerColor),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected
                  ? AppColors.neon
                  : theme.textTheme.bodyMedium?.color,
              size: AppIconSize.md,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected
                  ? AppColors.neon
                  : theme.textTheme.bodySmall?.color,
              size: AppIconSize.sm,
            ),
          ],
        ),
      ),
    );
  }
}
