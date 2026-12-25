import '../../core/error/failures.dart';
import '../../core/pagination/paginated.dart';

/// Reads the `{ items, nextCursor }` payload every paginated endpoint
/// returns (BACKEND_CONTRACT.md §1.3) into the app's own [PageResult].
///
/// One reader for every list, so no data source picks `nextCursor` out of a
/// map by hand and none of them disagrees about when a list is finished.
abstract final class PageEnvelope {
  /// Turns the envelope's `data` into a page of [T].
  ///
  /// [fromItem] reads one row. A row the app cannot read fails the whole
  /// page rather than being dropped: a list that quietly skips rows looks
  /// like data loss to the person reading it, and nothing downstream could
  /// tell the difference.
  static PageResult<T> read<T>(
    Object? data,
    T Function(Map<String, dynamic> row) fromItem,
  ) {
    if (data is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'page payload was ${data.runtimeType}, not an object',
      );
    }

    final items = data['items'];
    if (items is! List) {
      throw ServerFailure(
        debugDetail: 'page.items was ${items.runtimeType}, not a list',
      );
    }

    final cursor = data['nextCursor'];
    if (cursor != null && cursor is! String) {
      throw ServerFailure(
        debugDetail: 'page.nextCursor was ${cursor.runtimeType}, not a string',
      );
    }

    // An empty string would make hasNextPage true for ever. The contract
    // says null on the last page and only then, so anything blank is the end.
    final next = cursor as String?;

    return PageResult<T>(
      items: [
        for (final row in items)
          if (row is Map<String, dynamic>)
            fromItem(row)
          else
            throw ServerFailure(
              debugDetail: 'page row was ${row.runtimeType}, not an object',
            ),
      ],
      nextCursor: (next == null || next.isEmpty) ? null : next,
    );
  }

  /// Turns the envelope's `data` into a plain list, for the endpoints that
  /// are capped rather than paginated (`/transactions/between`, `/budgets`).
  static List<T> readList<T>(
    Object? data,
    T Function(Map<String, dynamic> row) fromItem,
  ) {
    if (data is! List) {
      throw ServerFailure(
        debugDetail: 'payload was ${data.runtimeType}, not a list',
      );
    }

    return [
      for (final row in data)
        if (row is Map<String, dynamic>)
          fromItem(row)
        else
          throw ServerFailure(
            debugDetail: 'row was ${row.runtimeType}, not an object',
          ),
    ];
  }
}
