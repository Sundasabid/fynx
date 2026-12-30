// Audit reference: AUDIT_REPORT.md — H28 (a filter sheet that cleared the
// filter when dismissed, a hardcoded six-category list the person's own
// categories were missing from, and a delete that said nothing when it
// failed), M9 (328-line screen) and H8.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../core/error/result.dart';
import '../../../core/pagination/paginated.dart';
import '../../../core/pagination/paginated_list_cubit.dart';
import '../../../core/utils/debouncer.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/pagination/paginated_list_view.dart';
import '../../../core/widgets/transaction_item.dart';
import '../../../domain/entities/transaction.dart';
import '../../../domain/repositories/transaction_repository.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import 'widgets/category_filter_sheet.dart';
import 'widgets/history_header.dart';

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
    // The person's own categories, not a hardcoded six. Anyone who had added
    // a category of their own could not filter the history by it (audit H28).
    final names = context
        .read<CategoryBloc>()
        .state
        .categories
        .map((category) => category.name)
        .toList(growable: false);

    final choice = await showCategoryFilterSheet(
      context,
      categories: names.isEmpty ? _fallbackCategories : names,
    );

    // Null means the sheet was dismissed, which is not the same as asking
    // for all of them.
    if (choice == null || !mounted) return;
    _category = switch (choice) {
      AllCategories() => null,
      OneCategory(:final name) => name,
    };
    _reloadWithFilters();
  }

  /// Used only before the account's categories have loaded.
  static const List<String> _fallbackCategories = [
    'Groceries',
    'Dining',
    'Transport',
    'Shopping',
    'Utilities',
    'Others',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        // Adding or deleting goes through TransactionBloc; the list reloads
        // its first page once the write lands, and says so when it does not.
        child: BlocListener<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              current.addSuccess ||
              current.deleteSuccess ||
              previous.failure != current.failure,
          listener: (context, state) {
            if (state.addSuccess || state.deleteSuccess) {
              _history.loadFirstPage();
              return;
            }
            final message = state.errorMessage;
            // A delete the server refused used to leave the row where it was
            // with nothing said, so the person could not tell whether it had
            // gone (audit H2).
            if (message != null) AppToast.error(context, message);
          },
          child: PaginatedListView<TransactionEntity>(
            cubit: _history,
            idOf: (tx) => tx.id,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            header: HistoryHeader(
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
}
