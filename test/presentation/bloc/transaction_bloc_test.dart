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

  @override
  Future<void> addTransaction(TransactionEntity transaction) async {
    _store.add(transaction);
  }

  @override
  Future<List<TransactionEntity>> getTransactions() async {
    return List.unmodifiable(_store);
  }

  @override
  Future<void> deleteTransaction(String id) async {
    _store.removeWhere((t) => t.id == id);
  }
}

class FakeBudgetRepository implements BudgetRepository {
  @override
  Future<List<BudgetEntity>> getBudgets() async => [];

  @override
  Future<void> saveBudget(BudgetEntity budget) async {}

  @override
  Future<void> updateSpentAmount(String category, double amount) async {
    // No matching budget for the category — mirrors FirestoreBudgetRepository,
    // which is a silent no-op in that case, not a thrown error.
  }

  @override
  Future<void> deleteBudget(String budgetId) async {}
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
}
