import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';

/// An in-memory [TransactionRepository] for tests.
///
/// This used to sit at the bottom of `lib/main.dart`, labelled TEST-ONLY but
/// shipping in every release build (audit L3). It now also stands in for the
/// paginated contract, so a bloc test can drive real paging without
/// a real backend.
class InMemoryTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> _store = [];

  /// Everything stored so far, in insertion order, for assertions.
  List<TransactionEntity> get stored => List.unmodifiable(_store);

  /// Newest first, matching what the API returns.
  List<TransactionEntity> get _newestFirst =>
      List<TransactionEntity>.from(_store)
        ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

  @override
  Future<Result<void>> addTransaction(TransactionEntity tx) async {
    _store.add(tx);
    return const Ok(null);
  }

  @override
  Future<Result<void>> deleteTransaction(String transactionId) async {
    // The refund is derived from the stored row, exactly as the server does
    // it — the caller passes an id and nothing else, so a fake that took the
    // figures as arguments would no longer be modelling anything real.
    final index = _store.indexWhere((tx) => tx.id == transactionId);
    if (index == -1) return const Ok(null);

    final removed = _store.removeAt(index);
    budgetRefunds.add(
      MapEntry(removed.category, removed.budgetImpactMinor),
    );
    return const Ok(null);
  }

  /// What each delete gave back to which budget, for assertions.
  final List<MapEntry<String, int>> budgetRefunds = [];

  @override
  Future<Result<PageResult<TransactionEntity>>> getTransactionPage(
    PageRequest request, {
    TransactionFilter filter = const TransactionFilter(),
  }) async {
    final rows = _newestFirst.where(filter.matches).toList();
    // The cursor is the last row's id — an opaque string the caller passes
    // back unread, which is the contract the real one keeps too.
    final start = request.cursor == null
        ? 0
        : rows.indexWhere((tx) => tx.id == request.cursor) + 1;
    final page = rows.skip(start).take(request.limit).toList();
    final hasMore = start + page.length < rows.length;
    return Ok(
      PageResult(
        items: page,
        nextCursor: hasMore && page.isNotEmpty ? page.last.id : null,
      ),
    );
  }

  @override
  Future<Result<List<TransactionEntity>>> getTransactionsBetween({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    int limit = 500,
  }) async {
    final rows = _newestFirst
        .where((tx) => !tx.dateTime.isBefore(from) && tx.dateTime.isBefore(to))
        .where((tx) => isIncome == null || tx.isIncome == isIncome)
        .take(limit)
        .toList();
    return Ok(rows);
  }

  @override
  Future<Result<List<TransactionEntity>>> getRecentTransactions({
    int limit = 20,
  }) async => Ok(_newestFirst.take(limit).toList());

  @override
  Future<Result<TransactionTotals>> getTotalsBetween({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = _newestFirst
        .where((tx) => !tx.dateTime.isBefore(from) && tx.dateTime.isBefore(to))
        .toList();
    var incomeMinor = 0;
    var expenseMinor = 0;
    final byCategoryMinor = <String, int>{};
    for (final tx in rows) {
      if (tx.isIncome) {
        incomeMinor += tx.amountMinor;
      } else {
        expenseMinor += tx.amountMinor;
        byCategoryMinor[tx.category] =
            (byCategoryMinor[tx.category] ?? 0) + tx.amountMinor;
      }
    }
    return Ok(
      TransactionTotals(
        incomeMinor: incomeMinor,
        expenseMinor: expenseMinor,
        byCategoryMinor: byCategoryMinor,
        count: rows.length,
      ),
    );
  }
}
