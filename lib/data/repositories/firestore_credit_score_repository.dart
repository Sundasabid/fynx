import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/credit_score.dart';
import '../../domain/repositories/credit_score_repository.dart';

class FirestoreCreditScoreRepository implements CreditScoreRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _userId => _auth.currentUser?.uid;

  @override
  Future<void> saveSnapshot(CreditScoreSnapshot snapshot) async {
    final uid = _userId;
    if (uid == null) return;

    // Keyed by month so recomputing within the same month overwrites in
    // place instead of accumulating duplicate docs.
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('credit_score_history')
        .doc(snapshot.monthKey)
        .set({
          'overallScore': snapshot.overallScore,
          'savedAt': Timestamp.fromDate(snapshot.savedAt),
        });
  }

  @override
  Future<List<CreditScoreSnapshot>> getRecentSnapshots({int months = 6}) async {
    final uid = _userId;
    if (uid == null) return [];

    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('credit_score_history')
        .orderBy('savedAt', descending: true)
        .limit(months)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return CreditScoreSnapshot(
        monthKey: doc.id,
        overallScore: (data['overallScore'] as num?)?.toInt() ?? 0,
        savedAt: (data['savedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<void> saveReferralConsent({required int score, required String band}) async {
    final uid = _userId;
    if (uid == null) throw Exception('User not logged in');

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('lender_referrals')
        .add({
          'score': score,
          'band': band,
          'consentedAt': Timestamp.fromDate(DateTime.now()),
        });
  }
}
