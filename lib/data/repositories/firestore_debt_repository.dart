import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/debt.dart';
import '../../domain/repositories/debt_repository.dart';

class FirestoreDebtRepository implements DebtRepository {
  FirestoreDebtRepository();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  Future<List<DebtEntity>> getDebts() async {
    final user = _auth.currentUser;
    if (user == null) return [];

    final snapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('debts')
        .orderBy('dateTime', descending: true)
        .get();

    final results = <DebtEntity>[];
    for (final doc in snapshot.docs) {
      try {
        final data = doc.data();
        results.add(DebtEntity(
          id: data['id'] ?? doc.id,
          personName: data['personName'] ?? 'Unknown',
          phoneNumber: data['phoneNumber'],
          amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
          dateTime: (data['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
          type: data['type'] == 'DebtType.borrowed' ? DebtType.borrowed : DebtType.lended,
          isSettled: data['isSettled'] ?? false,
        ));
      } catch (_) {
        // Skip a malformed doc rather than crash the whole list.
      }
    }
    return results;
  }

  @override
  Future<void> addDebt(DebtEntity debt) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('debts')
        .doc(debt.id)
        .set(_toMap(debt));
  }

  @override
  Future<void> updateDebt(DebtEntity debt) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('debts')
        .doc(debt.id)
        .set(_toMap(debt), SetOptions(merge: true));
  }

  @override
  Future<void> deleteDebt(String id) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('debts')
        .doc(id)
        .delete();
  }

  Map<String, dynamic> _toMap(DebtEntity debt) => {
        'id': debt.id,
        'personName': debt.personName,
        'phoneNumber': debt.phoneNumber,
        'amount': debt.amount,
        'dateTime': Timestamp.fromDate(debt.dateTime),
        'type': debt.type.toString(),
        'isSettled': debt.isSettled,
      };
}
