// lib/src/presentation/pages/history/transaction_history_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/transaction.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../../config/themes/app_colors.dart';
import '../../core/error/result.dart';
import '../../core/utils/debouncer.dart';
import '../../core/pagination/paginated.dart';
import '../../core/pagination/paginated_list_cubit.dart';
import '../../core/widgets/history_filter_bar.dart';
import '../../core/widgets/pagination/paginated_list_view.dart';
import '../../core/widgets/penny_icon_button.dart';
import '../../core/widgets/search_bar_widget.dart';
import '../../core/widgets/transaction_item.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../bloc/transaction_state.dart';
import 'export/export_page.dart';

class TransactionHistoryPage extends StatefulWidget {
  const TransactionHistoryPage({super.key});

  @override
  State<TransactionHistoryPage> createState() => _TransactionHistoryPageState();
}

class _TransactionHistoryPageState extends State<TransactionHistoryPage> {
  final _searchCtrl = TextEditingController();

  /// Search is a backend query, so it waits 300 ms for the user to stop
  /// typing instead of firing once per character (audit H7).
  final _searchDebounce = Debouncer();

  late final TransactionRepository _repository;
  late final PaginatedListCubit<TransactionEntity> _history;

  DateTimeRange? _range;
  String? _category;
  TransactionSource? _source;

  @override
  void initState() {
    super.initState();
    _repository = context.read<TransactionRepository>();
    // Twenty rows at a time, filtered in the query rather than in the page
    // (audit C1, H6).
    _history = PaginatedListCubit<TransactionEntity>(fetch: _fetchPage)
      ..loadFirstPage();
    _searchCtrl.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    _searchDebounce.dispose();
    _history.close();
    super.dispose();
  }

  Future<Result<PageResult<TransactionEntity>>> _fetchPage(
    PageRequest request,
  ) => _repository.getTransactionPage(request, filter: _filter);

  TransactionFilter get _filter => TransactionFilter(
    search: _searchCtrl.text,
    category: _category,
    source: _source,
    from: _range?.start,
    to: _range?.end.add(const Duration(days: 1)),
  );

  /// Any filter change starts the list again from page one.
  void _reloadWithFilters() {
    setState(() {});
    _history.loadFirstPage();
  }

  void _onSearchChanged() => _searchDebounce.run(() {
    // The timer outlives a fast back-navigation; the page may be gone.
    if (!mounted) return;
    _reloadWithFilters();
  });

  Future<void> _confirmDelete(TransactionEntity tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Transaction'),
        content: const Text(
          'Are you sure you want to delete this transaction? This will also '
          'update your budget and spending totals.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    context.read<TransactionBloc>().add(DeleteTransactionRequested(tx));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        // Adding or deleting goes through TransactionBloc; the list reloads
        // its first page once the write lands.
        child: BlocListener<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              current.addSuccess || current.deleteSuccess,
          listener: (context, state) => _history.loadFirstPage(),
          child: PaginatedListView<TransactionEntity>(
            cubit: _history,
            idOf: (tx) => tx.id,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            header: _HistoryHeader(
              searchController: _searchCtrl,
              range: _range,
              category: _category,
              source: _source,
              onSelectSource: (src) {
                _source = src;
                _reloadWithFilters();
              },
              onPickRange: _pickRange,
              onPickCategory: _pickCategory,
              onClearAll: () {
                _range = null;
                _category = null;
                _source = null;
                _searchCtrl.clear();
                // clear() fires the listener, which would queue a second,
                // identical reload 300 ms after this one.
                _searchDebounce.cancel();
                _reloadWithFilters();
              },
            ),
            emptyBuilder: (_) => Padding(
              padding: const EdgeInsets.only(top: 30),
              child: Center(
                child: Text(
                  'No transactions found.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            itemBuilder: (context, tx, _) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TransactionItem(
                tx: tx,
                onDelete: () => _confirmDelete(tx),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: AppColors.neon),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    _range = picked;
    _reloadWithFilters();
  }

  Future<void> _pickCategory() async {
    const cats = <String>[
      'Groceries',
      'Dining',
      'Transport',
      'Shopping',
      'Utilities',
      'Others',
    ];

    final picked = await showModalBottomSheet<String?>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          children: [
            ListTile(
              title: const Text('All Categories'),
              onTap: () => Navigator.of(sheetContext).pop(null),
            ),
            for (final c in cats)
              ListTile(
                title: Text(c),
                onTap: () => Navigator.of(sheetContext).pop(c),
              ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    _category = picked;
    _reloadWithFilters();
  }
}

/// Title row, search field and filter bar, scrolled above the rows.
class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({
    required this.searchController,
    required this.range,
    required this.category,
    required this.source,
    required this.onSelectSource,
    required this.onPickRange,
    required this.onPickCategory,
    required this.onClearAll,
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

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                const ExportPage(initialDataset: ExportDataset.history),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.neon.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.neon.withValues(alpha: 0.2)),
        ),
        child: Text(
          'Export',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w900,
            color: AppColors.neon,
          ),
        ),
      ),
    );
  }
}
