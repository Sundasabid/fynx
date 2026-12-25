import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../pagination/firestore_paging.dart';
import '../../core/money/money.dart';

class FirestoreTransactionRepository implements TransactionRepository {
  /// Both dependencies are injectable so the atomic write can be tested
  /// against a fake Firestore; production code passes neither.
  FirestoreTransactionRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? firebaseAuth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _transactions(String uid) =>
      _firestore.collection('users').doc(uid).collection('transactions');

  CollectionReference<Map<String, dynamic>> _budgets(String uid) =>
      _firestore.collection('users').doc(uid).collection('budgets');

  @override
  Future<Result<void>> addTransaction(TransactionEntity transaction) =>
      FirebaseErrorMapper.guard(() async {
        final uid = _requireUid();
        final batch = _firestore.batch();

        batch.set(
          _transactions(uid).doc(transaction.id),
          _toMap(transaction),
        );
        await _stageBudgetChange(
          batch: batch,
          uid: uid,
          category: transaction.category,
          deltaMinor: transaction.budgetImpactMinor,
        );

        await batch.commit();
      });

  @override
  Future<Result<PageResult<TransactionEntity>>> getTransactionPage(
    PageRequest request, {
    TransactionFilter filter = const TransactionFilter(),
  }) => FirebaseErrorMapper.guard(() async {
    final collection = _transactions(_requireUid());

    // The date range is the only part Firestore can do here: ordering is by
    // `date`, and adding an equality on `category` or `source`, or a prefix
    // match on `merchant`, would each need a composite index. Those are
    // applied to the page below instead, and the REST backend will take the
    // whole filter in one WHERE clause.
    Query<Map<String, dynamic>> query = collection;
    if (filter.from != null) {
      query = query.where(
        'date',
        isGreaterThanOrEqualTo: Timestamp.fromDate(filter.from!),
      );
    }
    if (filter.to != null) {
      query = query.where(
        'date',
        isLessThanOrEqualTo: Timestamp.fromDate(filter.to!),
      );
    }

    final page = await FirestorePaging.fetch(
      collection: collection,
      orderedQuery: query.orderBy('date', descending: true),
      request: request,
      parse: _fromDoc,
    );

    if (filter.isEmpty) return page;

    // Narrowing the page can leave it short, or empty while later pages
    // still hold matches; the cursor is unaffected, and the list controller
    // keeps asking until it has rows or runs out of pages.
    return PageResult(
      items: page.items.where(filter.matches).toList(growable: false),
      nextCursor: page.nextCursor,
    );
  });

  @override
  Future<Result<List<TransactionEntity>>> getTransactionsBetween({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    int limit = _windowLimit,
  }) => FirebaseErrorMapper.guard(() async {
    final snapshot = await _windowQuery(from: from, to: to, limit: limit).get();
    final rows = _parseAll(snapshot.docs);

    // `isIncome` is applied here rather than in the query: combining it with
    // the date range needs a composite Firestore index, and this window is
    // already bounded by date and by _windowLimit. The REST backend will do
    // this in SQL instead.
    if (isIncome == null) return rows;
    return rows.where((tx) => tx.isIncome == isIncome).toList(growable: false);
  });

  @override
  Future<Result<List<TransactionEntity>>> getRecentTransactions({
    int limit = 20,
  }) => FirebaseErrorMapper.guard(() async {
    final snapshot = await _transactions(_requireUid())
        .orderBy('date', descending: true)
        .limit(limit.clamp(1, _windowLimit))
        .get();
    return _parseAll(snapshot.docs);
  });

  @override
  Future<Result<TransactionTotals>> getTotalsBetween({
    required DateTime from,
    required DateTime to,
  }) => FirebaseErrorMapper.guard(() async {
    // Firestore cannot sum or group, so the window's documents are read and
    // folded here. Only the totals are kept, not the entities, and the
    // window is capped (see the interface note for the backend phase).
    final snapshot = await _windowQuery(from: from, to: to).get();

    var incomeMinor = 0;
    var expenseMinor = 0;
    final byCategoryMinor = <String, int>{};

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final amountMinor = data['amountMinor'] != null
          ? Money.fromJson(data['amountMinor'])
          : Money.fromLegacyMajor(data['amount']);
      if (data['isIncome'] == true) {
        incomeMinor += amountMinor;
      } else {
        expenseMinor += amountMinor;
        final category = (data['category'] as String?) ?? 'General';
        byCategoryMinor[category] =
            (byCategoryMinor[category] ?? 0) + amountMinor;
      }
    }

    return TransactionTotals(
      incomeMinor: incomeMinor,
      expenseMinor: expenseMinor,
      byCategoryMinor: byCategoryMinor,
      count: snapshot.docs.length,
    );
  });

  /// The most rows any single windowed read may return.
  ///
  /// A month of entries is tens, not thousands; this is the backstop that
  /// keeps a "narrow" query from quietly becoming a full-collection read.
  static const int _windowLimit = 500;

  /// A date-bounded query. Ordering and filtering on the single `date`
  /// field only, so it runs on Firestore's automatic index and needs no
  /// composite index of its own.
  Query<Map<String, dynamic>> _windowQuery({
    required DateTime from,
    required DateTime to,
    int limit = _windowLimit,
  }) => _transactions(_requireUid())
      .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
      .where('date', isLessThanOrEqualTo: Timestamp.fromDate(to))
      .orderBy('date', descending: true)
      .limit(limit.clamp(1, _windowLimit));

  List<TransactionEntity> _parseAll(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final results = <TransactionEntity>[];
    for (final doc in docs) {
      try {
        results.add(_fromDoc(doc));
      } catch (_) {
        // Skip a malformed doc rather than fail the whole list.
      }
    }
    return results;
  }

  @override
  Future<Result<void>> deleteTransaction({
    required String transactionId,
    required String category,
    required int budgetImpactMinor,
  }) => FirebaseErrorMapper.guard(() async {
    final uid = _requireUid();
    final batch = _firestore.batch();

    batch.delete(_transactions(uid).doc(transactionId));
    await _stageBudgetChange(
      batch: batch,
      uid: uid,
      // Giving the amount back, so the sign is flipped.
      category: category,
      deltaMinor: -budgetImpactMinor,
    );

    await batch.commit();
  });

  /// Adds the budget's `spent` update to [batch], if there is one to make.
  ///
  /// The lookup runs before the batch because neither a Firestore batch nor
  /// a client transaction can hold a query — only document reads. That is
  /// still safe: if the budget document is removed between this lookup and
  /// the commit, `update` fails and the whole batch is rejected, so the
  /// transaction is not written either.
  Future<void> _stageBudgetChange({
    required WriteBatch batch,
    required String uid,
    required String category,
    required int deltaMinor,
  }) async {
    if (deltaMinor == 0) return;

    final match = await _budgets(uid)
        .where('category', isEqualTo: category)
        .limit(1)
        .get();

    // No budget for this category is normal, not an error.
    if (match.docs.isEmpty) return;

    batch.update(match.docs.first.reference, {
      'spentMinor': FieldValue.increment(deltaMinor),
    });
  }

  TransactionEntity _fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return TransactionEntity(
      id: data['id'] ?? doc.id,
      merchant: data['merchant'] ?? 'Unknown',
      amountMinor: data['amountMinor'] != null
          ? Money.fromJson(data['amountMinor'])
          : Money.fromLegacyMajor(data['amount']),
      dateTime: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isIncome: data['isIncome'] ?? false,
      category: data['category'] ?? 'General',
      paymentMethod: data['paymentMethod'] ?? 'Cash',
      source: _parseSource(data['source']),
      receiptId: data['receiptId'],
      smsRecordId: data['smsRecordId'],
      voiceRecordId: data['voiceRecordId'],
    );
  }

  Map<String, dynamic> _toMap(TransactionEntity transaction) => {
    'id': transaction.id,
    'merchant': transaction.merchant,
    'amountMinor': transaction.amountMinor,
    'date': Timestamp.fromDate(transaction.dateTime),
    'isIncome': transaction.isIncome,
    'category': transaction.category,
    'paymentMethod': transaction.paymentMethod,
    'source': transaction.source.toString(),
    'receiptId': transaction.receiptId,
    'smsRecordId': transaction.smsRecordId,
    'voiceRecordId': transaction.voiceRecordId,
  };

  TransactionSource _parseSource(String? source) => switch (source) {
    'TransactionSource.receipt' => TransactionSource.receipt,
    'TransactionSource.sms' => TransactionSource.sms,
    'TransactionSource.voice' => TransactionSource.voice,
    _ => TransactionSource.manual,
  };
}
