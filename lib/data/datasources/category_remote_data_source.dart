import 'dart:async';

import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../models/category_dto.dart';
import '../models/page_envelope.dart';

/// HTTP calls for categories, plus the one piece of state a REST backend
/// needs that Firestore gave for free: a list that updates after a write.
///
/// Firestore pushed a new snapshot to every listener whenever anything
/// changed. Over HTTP the data source has to do that itself, so each write
/// refetches and pushes the result to the stream. There is deliberately **no
/// polling timer**: a category list changes only when this person edits it
/// from this app, so a timer would spend battery and mobile data to
/// rediscover what the app already knows (CLAUDE.md §1).
class CategoryRemoteDataSource {
  CategoryRemoteDataSource(this._client);

  final ApiClient _client;

  /// Pushes a fresh list after every write.
  final _updates = StreamController<List<CategoryDto>>.broadcast();

  /// The last list fetched, replayed to a screen that opens later so it is
  /// not blank while the first request is in flight.
  List<CategoryDto>? _latest;

  /// The fetch in progress, so two screens opening at once make one request.
  Future<List<CategoryDto>>? _inFlight;

  /// The category list, now and whenever it changes.
  ///
  /// A failure arrives as a stream error, which is what the repository
  /// interface documents: a `Result` per emission would make every widget
  /// unwrap every tick.
  Stream<List<CategoryDto>> watch() async* {
    final cached = _latest;
    if (cached != null) yield cached;

    yield await _fetch();
    yield* _updates.stream;
  }

  /// Refetches and tells every listener.
  Future<List<CategoryDto>> refresh() async {
    final rows = await _fetch();
    if (!_updates.isClosed) _updates.add(rows);
    return rows;
  }

  Future<void> add(CategoryDto dto) async {
    await _client.send('/categories', body: dto.toJson());
    await refresh();
  }

  Future<void> update(CategoryDto dto) async {
    await _client.send(
      '/categories/${dto.id}',
      method: 'PATCH',
      body: dto.toJson(),
    );
    await refresh();
  }

  Future<void> remove(String id) async {
    await _client.send('/categories/$id', method: 'DELETE');
    await refresh();
  }

  /// Puts the account back to the defaults the app declares.
  Future<void> resetToDefaults() async {
    await _client.send('/categories/reset');
    await refresh();
  }

  /// Closes the stream. Called when the app shuts down, so the controller
  /// does not outlive it (CLAUDE.md never-ignore rule 12).
  Future<void> dispose() => _updates.close();

  Future<List<CategoryDto>> _fetch() {
    final running = _inFlight;
    if (running != null) return running;

    final attempt = _client.get<List<CategoryDto>>(
      '/categories',
      query: {'limit': kBoundedCollectionLimit},
      fromData: (data) => PageEnvelope.readList(data, CategoryDto.fromJson),
    );
    _inFlight = attempt;

    return attempt
        .then((rows) {
          _latest = rows;
          return rows;
        })
        .whenComplete(() => _inFlight = null);
  }
}
