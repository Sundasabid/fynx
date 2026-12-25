import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../models/page_envelope.dart';
import '../models/transaction_dto.dart';

/// HTTP calls for transactions, and nothing else.
///
/// No business rules, no `Failure` mapping, no caching — those belong to the
/// repository above it (CLAUDE.md §2E). What lives here is the endpoint
/// path, the query string and the DTO.
class TransactionRemoteDataSource {
  const TransactionRemoteDataSource(this._client);

  final ApiClient _client;

  Future<PageResult<TransactionDto>> page(
    PageRequest request, {
    TransactionFilter filter = const TransactionFilter(),
    CancelToken? cancelToken,
  }) {
    return _client.get(
      '/transactions',
      query: {
        'cursor': request.cursor,
        'limit': request.limit,
        // The whole filter goes to the server. Filtering a page the app has
        // already fetched only ever searches the rows that happened to load
        // (audit H6), which is the compromise this endpoint removes.
        'search': _trimmed(filter.search),
        'category': filter.category,
        'source': filter.source?.name,
        'from': filter.from?.toUtc().toIso8601String(),
        'to': filter.to?.toUtc().toIso8601String(),
      },
      cancelToken: cancelToken,
      fromData: (data) => PageEnvelope.read(data, TransactionDto.fromJson),
    );
  }

  Future<List<TransactionDto>> between({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    required int limit,
    CancelToken? cancelToken,
  }) {
    return _client.get(
      '/transactions/between',
      query: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
        'isIncome': isIncome,
        'limit': limit,
      },
      cancelToken: cancelToken,
      fromData: (data) => PageEnvelope.readList(data, TransactionDto.fromJson),
    );
  }

  Future<List<TransactionDto>> recent({
    required int limit,
    CancelToken? cancelToken,
  }) {
    return _client.get(
      '/transactions/recent',
      query: {'limit': limit},
      cancelToken: cancelToken,
      fromData: (data) => PageEnvelope.readList(data, TransactionDto.fromJson),
    );
  }

  Future<TransactionTotals> totals({
    required DateTime from,
    required DateTime to,
    CancelToken? cancelToken,
  }) {
    return _client.get(
      '/transactions/totals',
      query: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
      cancelToken: cancelToken,
      fromData: _totalsFromJson,
    );
  }

  /// Creates the transaction and moves the budget, in one atomic server-side
  /// write (audit C5). The id is the app's own, so an entry made offline
  /// keeps its identity when it syncs (BACKEND_CONTRACT.md §1.4).
  Future<void> create(TransactionDto dto, {CancelToken? cancelToken}) {
    return _client.send(
      '/transactions',
      body: dto.toJson(),
      cancelToken: cancelToken,
    );
  }

  /// Deletes the transaction and reverses the budget move.
  ///
  /// Only the id is sent: the server derives the category and the budget
  /// impact from the stored row, because it knows them and the client should
  /// not be authoritative about them (BACKEND_CONTRACT.md §2.2).
  Future<void> delete(String id, {CancelToken? cancelToken}) {
    return _client.send(
      '/transactions/$id',
      method: 'DELETE',
      cancelToken: cancelToken,
    );
  }

  static String? _trimmed(String? value) {
    final text = value?.trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  static TransactionTotals _totalsFromJson(Object? data) {
    if (data is! Map<String, dynamic>) return const TransactionTotals.empty();

    final byCategory = data['byCategoryMinor'];

    return TransactionTotals(
      incomeMinor: _int(data['incomeMinor']),
      expenseMinor: _int(data['expenseMinor']),
      byCategoryMinor: byCategory is Map
          ? {
              for (final entry in byCategory.entries)
                '${entry.key}': _int(entry.value),
            }
          : const {},
      count: _int(data['count']),
    );
  }

  /// A total the server could not compute is zero, not a crash.
  ///
  /// This is the one place a missing figure is read leniently: an aggregate
  /// is derived data, a screen showing 0 for an empty window is right, and
  /// failing a dashboard over an absent key would be worse than showing it.
  static int _int(Object? raw) => switch (raw) {
    final int value => value,
    final double value => value.round(),
    final String value => int.tryParse(value) ?? 0,
    _ => 0,
  };
}
