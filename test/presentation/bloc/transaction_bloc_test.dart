// Regression test for the "receipts/SMS add successfully but Total Spend
// doesn't update" bug. Root cause: call sites (receipt_process_helper.dart,
// sms_forward_process_helper.dart) used to dispatch a second, independent
// LoadTransactionsRequested right after AddTransactionRequested. Since
// they're different event types, flutter_bloc processes them concurrently,
// so the extra reload could race the reload TransactionBloc already performs
// internally after a successful add and clobber it with a stale read. Fixed
// by removing the redundant dispatch — this test guards the underlying
// contract those call sites rely on: a single AddTransactionRequested must,
// on its own, leave state.recentTransactions containing the new transaction.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/domain/entities/budget.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/budget_repository.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';

class FakeTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> _store = [];

  /// Set to make the next write fail, so a bloc's error path can be checked.
  Failure? failWith;

  @override
  Future<Result<void>> addTransaction(TransactionEntity transaction) async {
    final failure = failWith;
    if (failure != null) return Err(failure);
    _store.add(transaction);
    return const Ok(null);
  }

  @override
  Future<Result<List<TransactionEntity>>> getTransactionsBetween({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    int limit = 500,
  }) async {
    final failure = failWith;
    if (failure != null) return Err(failure);
    return Ok(
      _store
          .where((t) => !t.dateTime.isBefore(from) && !t.dateTime.isAfter(to))
          .where((t) => isIncome == null || t.isIncome == isIncome)
          .take(limit)
          .toList(),
    );
  }

  @override
  Future<Result<List<TransactionEntity>>> getRecentTransactions({
    int limit = 20,
  }) async {
    final failure = failWith;
    if (failure != null) return Err(failure);
    return Ok(_store.take(limit).toList());
  }

  @override
  Future<Result<PageResult<TransactionEntity>>> getTransactionPage(
    PageRequest request, {
    TransactionFilter filter = const TransactionFilter(),
  }) async {
    final failure = failWith;
    if (failure != null) return Err(failure);
    return Ok(PageResult.last(_store.where(filter.matches).toList()));
  }

  @override
  Future<Result<TransactionTotals>> getTotalsBetween({
    required DateTime from,
    required DateTime to,
  }) async {
    final failure = failWith;
    if (failure != null) return Err(failure);
    return const Ok(TransactionTotals.empty());
  }

  /// Every delete the bloc asked for, so a test can check it passed the
  /// category and refund the repository needs for its atomic write.
  final List<({String id, String category, double budgetImpact})> deletes = [];

  @override
  Future<Result<void>> deleteTransaction({
    required String transactionId,
    required String category,
    required double budgetImpact,
  }) async {
    deletes.add((
      id: transactionId,
      category: category,
      budgetImpact: budgetImpact,
    ));
    final failure = failWith;
    if (failure != null) return Err(failure);
    _store.removeWhere((t) => t.id == transactionId);
    return const Ok(null);
  }
}

class FakeBudgetRepository implements BudgetRepository {
  @override
  Future<Result<List<BudgetEntity>>> getBudgets() async => const Ok([]);

  @override
  Future<Result<void>> saveBudget(BudgetEntity budget) async => const Ok(null);

  @override
  Future<Result<void>> updateSpentAmount(String category, double amount) async {
    // No matching budget for the category — mirrors FirestoreBudgetRepository,
    // which is a silent no-op in that case, not a thrown error.
    return const Ok(null);
  }

  @override
  Future<Result<void>> deleteBudget(String budgetId) async => const Ok(null);
}

void main() {
  late FakeTransactionRepository txRepo;
  late FakeBudgetRepository budgetRepo;

  setUp(() {
    txRepo = FakeTransactionRepository();
    budgetRepo = FakeBudgetRepository();
  });

  TransactionBloc buildBloc() => TransactionBloc(repository: txRepo);

  final receiptTx = TransactionEntity(
    id: 'tx_1',
    merchant: 'Corner Store',
    category: 'other',
    amount: 500,
    dateTime: DateTime.now(),
    paymentMethod: 'Cash',
    isIncome: false,
    source: TransactionSource.receipt,
    receiptId: '1',
  );

  blocTest<TransactionBloc, TransactionState>(
    'a single AddTransactionRequested is enough for the new transaction to '
    'show up in state.recentTransactions (no follow-up LoadTransactionsRequested '
    'needed)',
    build: buildBloc,
    act: (bloc) => bloc.add(AddTransactionRequested(receiptTx)),
    expect: () => [
      isA<TransactionState>().having((s) => s.isLoading, 'isLoading', true),
      isA<TransactionState>()
          .having((s) => s.isLoading, 'isLoading', false)
          .having((s) => s.addSuccess, 'addSuccess', true)
          .having((s) => s.recentTransactions, 'recentTransactions', [
            receiptTx,
          ]),
    ],
  );

  blocTest<TransactionBloc, TransactionState>(
    'a failed add leaves a typed failure in state and a friendly message, '
    'never exception text (audit H2)',
    build: () {
      txRepo.failWith = const NetworkFailure(debugDetail: 'SocketException: ...');
      return buildBloc();
    },
    act: (bloc) => bloc.add(AddTransactionRequested(receiptTx)),
    expect: () => [
      isA<TransactionState>().having((s) => s.isLoading, 'isLoading', true),
      isA<TransactionState>()
          .having((s) => s.isLoading, 'isLoading', false)
          .having((s) => s.addSuccess, 'addSuccess', false)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>())
          .having(
            (s) => s.errorMessage,
            'errorMessage',
            'No internet connection. Please try again.',
          ),
    ],
  );

  blocTest<TransactionBloc, TransactionState>(
    'a delete hands the repository the category and refund it needs to undo '
    'the budget in the same write (audit C5)',
    build: buildBloc,
    seed: () => TransactionState.initial(),
    act: (bloc) => bloc.add(DeleteTransactionRequested(receiptTx)),
    verify: (_) {
      expect(txRepo.deletes, hasLength(1));
      expect(txRepo.deletes.single.id, 'tx_1');
      expect(txRepo.deletes.single.category, 'other');
      expect(txRepo.deletes.single.budgetImpact, 500);
    },
  );
}
