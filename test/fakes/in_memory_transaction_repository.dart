import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';

/// An in-memory [TransactionRepository] for tests.
///
/// This used to sit at the bottom of `lib/main.dart`, labelled TEST-ONLY but
/// shipping in every release build (audit L3). Nothing references it yet; it
/// is kept because a fake that matches the real repository's ordering
/// contract is worth having when the transaction use cases get tests.
class InMemoryTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> _store = [];

  /// Everything stored so far, in insertion order, for assertions.
  List<TransactionEntity> get stored => List.unmodifiable(_store);

  @override
  Future<void> addTransaction(TransactionEntity tx) async {
    _store.add(tx);
  }

  /// Newest first, matching `FirestoreTransactionRepository`.
  @override
  Future<List<TransactionEntity>> getTransactions() async {
    final list = List<TransactionEntity>.from(_store);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return list;
  }

  @override
  Future<void> deleteTransaction(String id) async {
    _store.removeWhere((tx) => tx.id == id);
  }
}
