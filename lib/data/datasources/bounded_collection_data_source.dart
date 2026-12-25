import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../models/page_envelope.dart';

/// The CRUD shape that vaults, debts and subscriptions all share.
///
/// Three collections with the same four endpoints, the same cap and the same
/// client-supplied id. Written once rather than three times (CLAUDE.md §10,
/// DRY) — and so that a fix to any of it is a fix to all three, instead of
/// two of them and a bug.
///
/// Only for collections that are small by their nature. A list that can grow
/// belongs in a paginated data source, not here.
class BoundedCollectionDataSource<D> {
  const BoundedCollectionDataSource({
    required ApiClient client,
    required String path,
    required D Function(Map<String, dynamic> row) fromJson,
    required Map<String, dynamic> Function(D dto) toJson,
    required String Function(D dto) idOf,
  }) : _client = client,
       _path = path,
       _fromJson = fromJson,
       _toJson = toJson,
       _idOf = idOf;

  final ApiClient _client;

  /// The collection route, e.g. `/vaults`.
  final String _path;

  final D Function(Map<String, dynamic> row) _fromJson;
  final Map<String, dynamic> Function(D dto) _toJson;
  final String Function(D dto) _idOf;

  /// The whole collection, newest first.
  ///
  /// Not paginated — a person has a handful, and every screen that lists
  /// them also totals them, so paging would break the totals for no gain.
  /// The cap is sent regardless, so the read can never be unbounded
  /// (audit C1).
  Future<List<D>> all() {
    return _client.get(
      _path,
      query: {'limit': kBoundedCollectionLimit},
      fromData: (data) => PageEnvelope.readList(data, _fromJson),
    );
  }

  /// Creates with the app's own id, so a record made offline keeps its
  /// identity when it syncs (BACKEND_CONTRACT.md §1.4).
  Future<void> add(D dto) => _client.send(_path, body: _toJson(dto));

  Future<void> update(D dto) =>
      _client.send('$_path/${_idOf(dto)}', method: 'PATCH', body: _toJson(dto));

  Future<void> remove(String id) =>
      _client.send('$_path/$id', method: 'DELETE');
}
