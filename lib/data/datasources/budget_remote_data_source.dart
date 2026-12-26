import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../models/budget_dto.dart';
import '../models/page_envelope.dart';

/// HTTP calls for budgets, and nothing else.
class BudgetRemoteDataSource {
  const BudgetRemoteDataSource(this._client);

  final ApiClient _client;

  /// Every budget, newest period first.
  ///
  /// Not paginated: a person has a handful, and every screen that lists them
  /// also totals them, so paging would break the totals for no gain. The
  /// limit is sent anyway, so the read can never be unbounded (audit C1).
  Future<List<BudgetDto>> all() {
    return _client.get(
      '/budgets',
      query: {'limit': kBoundedCollectionLimit},
      fromData: (data) => PageEnvelope.readList(data, BudgetDto.fromJson),
    );
  }

  /// Upsert. The app supplies the id, so re-saving an edited budget replaces
  /// it rather than creating a second one for the same category.
  Future<void> save(BudgetDto dto) {
    return _client.send(
      '/budgets/${dto.id}',
      method: 'PUT',
      body: dto.toJson(),
    );
  }

  /// Sets a category's spent figure to an absolute amount.
  ///
  /// Absolute, not a delta: an increment drifts the moment one is applied
  /// twice or lost, and nothing in the app reconciles a budget against the
  /// ledger afterwards. The server can recompute the truth from the
  /// transactions table, which is why this is the only path that writes it
  /// outside a transaction's own atomic write.
  Future<void> setSpent(String category, int amountMinor) {
    return _client.send(
      '/budgets/by-category/${Uri.encodeComponent(category)}/spent',
      method: 'PATCH',
      body: {'spentMinor': amountMinor},
    );
  }

  Future<void> remove(String id) {
    return _client.send('/budgets/$id', method: 'DELETE');
  }
}
