import '../../core/error/result.dart';
import '../entities/transaction.dart';

/// Contract for transaction data operations.
///
/// The domain layer depends ONLY on this interface. Every method returns a
/// [Result], never throws: the data layer maps backend exceptions to
/// `Failure` so nothing above it has to know what a `FirebaseException` is.
abstract class TransactionRepository {
  /// Adds a transaction (manual, receipt, SMS or voice).
  Future<Result<void>> addTransaction(TransactionEntity transaction);

  /// Fetches transactions, newest first.
  Future<Result<List<TransactionEntity>>> getTransactions();

  /// Deletes a transaction by its id.
  Future<Result<void>> deleteTransaction(String id);
}
