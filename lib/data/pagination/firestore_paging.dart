import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/pagination/paginated.dart';

/// Runs one page of a Firestore query, the same way for every collection.
///
/// `limit()` plus `startAfterDocument()` is the whole of it (audit C1). The
/// cursor travelling through the domain layer is the last document's id, not
/// a `DocumentSnapshot`, so nothing above `lib/data` has to know Firestore
/// exists; resolving that id costs one extra document read per page, which
/// is the simplest thing that works until the REST backend returns its own
/// cursor.
abstract final class FirestorePaging {
  static Future<PageResult<T>> fetch<T>({
    required CollectionReference<Map<String, dynamic>> collection,
    required Query<Map<String, dynamic>> orderedQuery,
    required PageRequest request,
    required T Function(QueryDocumentSnapshot<Map<String, dynamic>> doc) parse,
  }) async {
    var query = orderedQuery.limit(request.limit);

    final cursor = request.cursor;
    if (cursor != null) {
      final cursorDoc = await collection.doc(cursor).get();
      // A cursor whose document has since been deleted would otherwise throw;
      // starting from the top again is better than failing the screen.
      if (cursorDoc.exists) query = query.startAfterDocument(cursorDoc);
    }

    final snapshot = await query.get();

    final items = <T>[];
    for (final doc in snapshot.docs) {
      try {
        items.add(parse(doc));
      } catch (_) {
        // Skip a malformed document rather than fail the whole page.
      }
    }

    // A full page means there is probably another one. Asking for it and
    // getting nothing back is one wasted request on an exact multiple, which
    // is cheaper than counting the collection.
    final hasMore = snapshot.docs.length == request.limit;

    return PageResult<T>(
      items: items,
      nextCursor: hasMore ? snapshot.docs.last.id : null,
    );
  }
}
