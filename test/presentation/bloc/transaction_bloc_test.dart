// Regression test for the "receipts/SMS add successfully but Total Spend
// doesn't update" bug. Root cause: call sites (receipt_process_helper.dart,
// sms_forward_process_helper.dart) used to dispatch a second, independent
// LoadTransactionsRequested right after AddTransactionRequested. Since
// they're different event types, flutter_bloc processes them concurrently,
// so the extra reload could race the reload TransactionBloc already performs
// internally after a successful add and clobber it with a stale read. Fixed
// by removing the redundant dispatch — this test guards the underlying
// contract those call sites rely on: a single AddTransactionRequested must,
// on its own, leave state.transactions containing the new transaction.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/domain/entities/budget.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/budget_repository.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/domain/usecases/transaction/add_transaction.dart';
import 'package:penny/domain/usecases/transaction/delete_transaction.dart';
import 'package:penny/domain/usecases/transaction/get_transactions.dart';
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
  Future<Result<List<TransactionEntity>>> getTransactions() async {
    final failure = failWith;
    if (failure != null) return Err(failure);
    return Ok(List.unmodifiable(_store));
  }

  @override
  Future<Result<void>> deleteTransaction(String id) async {
    final failure = failWith;
    if (failure != null) return Err(failure);
    _store.removeWhere((t) => t.id == id);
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

  TransactionBloc buildBloc() => TransactionBloc(
        addTransaction: AddTransactionUseCase(txRepo, budgetRepo),
        getTransactions: GetTransactionsUseCase(txRepo),
        deleteTransaction: DeleteTransactionUseCase(txRepo, budgetRepo),
      );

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
    'show up in state.transactions (no follow-up LoadTransactionsRequested needed)',
    build: buildBloc,
    act: (bloc) => bloc.add(AddTransactionRequested(receiptTx)),
    expect: () => [
      isA<TransactionState>().having((s) => s.isLoading, 'isLoading', true),
      isA<TransactionState>()
          .having((s) => s.isLoading, 'isLoading', false)
          .having((s) => s.addSuccess, 'addSuccess', true)
          .having((s) => s.transactions, 'transactions', [receiptTx]),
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
}
