import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../core/widgets/history_filter_bar.dart';
import '../../../../core/widgets/penny_icon_button.dart';
import '../../../../core/widgets/search_bar_widget.dart';
import '../../../../domain/entities/transaction.dart';
import '../../export/export_page.dart';

/// Title row, search field and filter bar, scrolled above the rows.
class HistoryHeader extends StatelessWidget {
  const HistoryHeader({
    required this.searchController,
    required this.range,
    required this.category,
    required this.source,
    required this.onSelectSource,
    required this.onPickRange,
    required this.onPickCategory,
    required this.onClearAll,
    super.key,
  });

  final TextEditingController searchController;
  final DateTimeRange? range;
  final String? category;
  final TransactionSource? source;
  final ValueChanged<TransactionSource?> onSelectSource;
  final VoidCallback onPickRange;
  final VoidCallback onPickCategory;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PennyBackButton(),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Transaction\nHistory',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const _ExportButton(),
            ],
          ),
          const SizedBox(height: 14),
          SearchBarWidget(controller: searchController),
          const SizedBox(height: 14),
          HistoryFilterBar(
            selectedRange: range,
            selectedCategory: category,
            selectedSource: source,
            onSelectSource: onSelectSource,
            onPickRange: onPickRange,
            onPickCategory: onPickCategory,
            onClearAll: onClearAll,
          ),
        ],
      ),
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      label: 'Export your transaction history',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () =>
              context.push(Routes.export, extra: ExportDataset.history),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.neon.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.neon.withValues(alpha: 0.2)),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Center(
                  child: Text(
                    'Export',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.neon,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
