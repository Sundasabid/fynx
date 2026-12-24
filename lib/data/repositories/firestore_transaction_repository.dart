import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../error/firebase_error_mapper.dart';

class FirestoreTransactionRepository implements TransactionRepository {
  FirestoreTransactionRepository();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _transactions(String uid) =>
      _firestore.collection('users').doc(uid).collection('transactions');

  @override
  Future<Result<void>> addTransaction(TransactionEntity transaction) =>
      FirebaseErrorMapper.guard(() async {
        await _transactions(
          _requireUid(),
        ).doc(transaction.id).set(_toMap(transaction));
      });

  @override
  Future<Result<List<TransactionEntity>>> getTransactions() =>
      FirebaseErrorMapper.guard(() async {
        final uid = _auth.currentUser?.uid;
        if (uid == null) return const <TransactionEntity>[];

        final snapshot =
            await _transactions(uid).orderBy('date', descending: true).get();

        final results = <TransactionEntity>[];
        for (final doc in snapshot.docs) {
          try {
            results.add(_fromDoc(doc));
          } catch (_) {
            // Skip a malformed doc rather than fail the whole list.
          }
        }
        return results;
      });

  @override
  Future<Result<void>> deleteTransaction(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _transactions(_requireUid()).doc(id).delete();
      });

  TransactionEntity _fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return TransactionEntity(
      id: data['id'] ?? doc.id,
      merchant: data['merchant'] ?? 'Unknown',
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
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
    'amount': transaction.amount,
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
