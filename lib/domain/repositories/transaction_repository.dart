import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/transaction.dart';

/// Contract for transaction data operations.
///
/// The domain layer depends ONLY on this interface. Every method returns a
/// [Result], never throws: the data layer maps backend exceptions to
/// `Failure` so nothing above it has to know what a `FirebaseException` is.
abstract class TransactionRepository {
  /// Adds a transaction (manual, receipt, SMS or voice) and moves the
  /// matching budget's `spent` by [TransactionEntity.budgetImpact].
  ///
  /// Both writes land together or not at all (audit C5): a half-applied save
  /// would leave the budget disagreeing with the ledger, and nothing in the
  /// app reconciles the two afterwards.
  Future<Result<void>> addTransaction(TransactionEntity transaction);

  /// One page of transactions, newest first (audit C1).
  ///
  /// There is deliberately no "fetch them all": the history screen shows
  /// twenty rows at a time and everything else here asks a narrow question
  /// instead (CLAUDE.md never-ignore rules 2 and 9).
  /// [filter] is applied by the data layer, not by the screen: filtering a
  /// page that has already been fetched would only ever search the rows
  /// happening to be loaded (audit H6).
  Future<Result<PageResult<TransactionEntity>>> getTransactionPage(
    PageRequest request, {
    TransactionFilter filter,
  });

  /// Transactions inside one date window, newest first.
  ///
  /// This is what the dashboard, insights, analytics, the co-pilot and the
  /// credit score use: a month or a quarter, not the whole ledger. [limit]
  /// caps the window so an unusually busy period still cannot pull down an
  /// unbounded number of rows.
  Future<Result<List<TransactionEntity>>> getTransactionsBetween({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    int limit,
  });

  /// The most recent [limit] transactions, newest first — a dashboard's
  /// "recent activity" strip, or the context handed to the AI.
  Future<Result<List<TransactionEntity>>> getRecentTransactions({int limit});

  /// Totals for one date window, computed without holding the rows.
  ///
  /// Firestore has no GROUP BY, so this still reads the window's documents;
  /// it exists so screens stop keeping thousands of entities in memory, and
  /// so the REST backend can answer it with one aggregate query.
  Future<Result<TransactionTotals>> getTotalsBetween({
    required DateTime from,
    required DateTime to,
  });

  /// Deletes a transaction and gives [budgetImpactMinor] back to
  /// [category]'s budget, in the same single atomic write as
  /// [addTransaction].
  ///
  /// Takes the three fields rather than the entity because the callers that
  /// delete a receipt or a forwarded SMS hold that record, not the
  /// transaction it created; pass [TransactionEntity.budgetImpactMinor] when
  /// you do have the entity. A [budgetImpactMinor] of 0 touches no budget.
  Future<Result<void>> deleteTransaction({
    required String transactionId,
    required String category,
    required int budgetImpactMinor,
  });
}

/// What the history screen is asking to see.
///
/// Every field is optional; an empty filter means "everything, newest
/// first". The data layer decides how much of it the backend can do and how
/// much it has to apply itself.
class TransactionFilter {
  const TransactionFilter({
    this.search,
    this.category,
    this.source,
    this.from,
    this.to,
  });

  /// Matched against merchant, category and payment method.
  final String? search;

  final String? category;
  final TransactionSource? source;
  final DateTime? from;
  final DateTime? to;

  bool get isEmpty =>
      (search == null || search!.trim().isEmpty) &&
      category == null &&
      source == null &&
      from == null &&
      to == null;

  /// Whether [transaction] belongs in the result.
  ///
  /// Lives here, next to the fields, so the data layer and any future
  /// backend adapter agree on what each field means.
  bool matches(TransactionEntity transaction) {
    final term = search?.trim().toLowerCase();
    if (term != null && term.isNotEmpty) {
      final haystack = [
        transaction.merchant,
        transaction.category,
        transaction.paymentMethod,
      ].join(' ').toLowerCase();
      if (!haystack.contains(term)) return false;
    }

    if (category != null && transaction.category != category) return false;
    if (source != null && transaction.source != source) return false;

    return true;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransactionFilter &&
          other.search == search &&
          other.category == category &&
          other.source == source &&
          other.from == from &&
          other.to == to);

  @override
  int get hashCode => Object.hash(search, category, source, from, to);
}

/// Money in, money out and per-category spend for a date window.
class TransactionTotals {
  const TransactionTotals({
    required this.incomeMinor,
    required this.expenseMinor,
    required this.byCategoryMinor,
    required this.count,
  });

  const TransactionTotals.empty()
    : incomeMinor = 0,
      expenseMinor = 0,
      byCategoryMinor = const {},
      count = 0;

  /// All in minor units (paise), summed as integers so the total of a long
  /// window is exact. See [Money].
  final int incomeMinor;
  final int expenseMinor;

  /// Spend per category name. Income is not included.
  final Map<String, int> byCategoryMinor;

  /// How many transactions the window held.
  final int count;

  int get balanceMinor => incomeMinor - expenseMinor;
}
