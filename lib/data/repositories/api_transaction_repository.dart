import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../datasources/transaction_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/transaction_dto.dart';

/// [TransactionRepository] over the REST API.
///
/// The Firestore implementation's replacement. Everything above this file —
/// blocs, use cases, screens — is untouched by the swap, because both
/// implement the same interface and both return `Result<T>` (CLAUDE.md §2D).
///
/// Every method is wrapped in [DioErrorMapper.guard], so nothing throws past
/// this layer: a caller gets `Ok` or an `Err` holding a typed `Failure`, and
/// never a `DioException`.
///
/// No `CancelToken` is exposed, deliberately. CLAUDE.md §1 asks for requests
/// to be cancelled when a screen closes, but `CancelToken` is a dio type and
/// the interface is in the domain layer, which must not import dio. Taking
/// one here anyway would be a parameter no caller could reach, since DI
/// hands out the interface. Expressing cancellation properly needs a
/// domain-level handle on every repository — a change worth making on its
/// own, not smuggled in here. Until then dio's per-stage timeouts bound
/// every request, so the cost of a request outliving its screen is wasted
/// bytes rather than a stuck screen.
class ApiTransactionRepository implements TransactionRepository {
  const ApiTransactionRepository(this._remote);

  final TransactionRemoteDataSource _remote;

  @override
  Future<Result<void>> addTransaction(TransactionEntity transaction) {
    return DioErrorMapper.guard(
      () => _remote.create(TransactionDto.fromEntity(transaction)),
    );
  }

  @override
  Future<Result<PageResult<TransactionEntity>>> getTransactionPage(
    PageRequest request, {
    TransactionFilter filter = const TransactionFilter(),
  }) {
    return DioErrorMapper.guard(() async {
      final page = await _remote.page(request, filter: filter);
      return PageResult<TransactionEntity>(
        items: [for (final dto in page.items) dto.toEntity()],
        nextCursor: page.nextCursor,
      );
    });
  }

  @override
  Future<Result<List<TransactionEntity>>> getTransactionsBetween({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    int limit = kBoundedCollectionLimit,
  }) {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.between(
        from: from,
        to: to,
        isIncome: isIncome,
        // Clamped here rather than trusted from the caller: the server
        // refuses an oversized limit with a 400, and a screen asking for one
        // has a bug that should surface as a bug, not as a blank list.
        limit: limit.clamp(1, kBoundedCollectionLimit),
      );
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<List<TransactionEntity>>> getRecentTransactions({
    int limit = 10,
  }) {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.recent(
        limit: limit.clamp(1, kBoundedCollectionLimit),
      );
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<TransactionTotals>> getTotalsBetween({
    required DateTime from,
    required DateTime to,
  }) {
    return DioErrorMapper.guard(() => _remote.totals(from: from, to: to));
  }

  @override
  Future<Result<void>> deleteTransaction({
    required String transactionId,
    required String category,
    required int budgetImpactMinor,
  }) {
    // `category` and `budgetImpactMinor` are not sent. The server reads them
    // off the stored row, which is both more correct and one less thing a
    // caller can get wrong; the interface still takes them because the
    // Firestore implementation needs them until it goes.
    return DioErrorMapper.guard(() => _remote.delete(transactionId));
  }
}
