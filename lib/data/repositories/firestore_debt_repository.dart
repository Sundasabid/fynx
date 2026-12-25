import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/debt.dart';
import '../../domain/repositories/debt_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../../core/money/money.dart';

class FirestoreDebtRepository implements DebtRepository {
  FirestoreDebtRepository();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _debts(String uid) =>
      _firestore.collection('users').doc(uid).collection('debts');

  @override
  Future<Result<List<DebtEntity>>> getDebts() =>
      FirebaseErrorMapper.guard(() async {
        final snapshot = await _debts(
          _requireUid(),
        ).orderBy('dateTime', descending: true).limit(kBoundedCollectionLimit).get();

        final results = <DebtEntity>[];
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
  Future<Result<void>> addDebt(DebtEntity debt) =>
      FirebaseErrorMapper.guard(() async {
        await _debts(_requireUid()).doc(debt.id).set(_toMap(debt));
      });

  @override
  Future<Result<void>> updateDebt(DebtEntity debt) =>
      FirebaseErrorMapper.guard(() async {
        await _debts(
          _requireUid(),
        ).doc(debt.id).set(_toMap(debt), SetOptions(merge: true));
      });

  @override
  Future<Result<void>> deleteDebt(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _debts(_requireUid()).doc(id).delete();
      });

  DebtEntity _fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return DebtEntity(
      id: data['id'] ?? doc.id,
      personName: data['personName'] ?? 'Unknown',
      phoneNumber: data['phoneNumber'],
      amountMinor: data['amountMinor'] != null
          ? Money.fromJson(data['amountMinor'])
          : Money.fromLegacyMajor(data['amount']),
      dateTime: (data['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      type: data['type'] == 'DebtType.borrowed'
          ? DebtType.borrowed
          : DebtType.lended,
      isSettled: data['isSettled'] ?? false,
    );
  }

  Map<String, dynamic> _toMap(DebtEntity debt) => {
    'id': debt.id,
    'personName': debt.personName,
    'phoneNumber': debt.phoneNumber,
    'amountMinor': debt.amountMinor,
    'dateTime': Timestamp.fromDate(debt.dateTime),
    'type': debt.type.toString(),
    'isSettled': debt.isSettled,
  };
}
