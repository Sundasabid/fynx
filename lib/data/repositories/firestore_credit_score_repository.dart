import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../domain/entities/credit_score.dart';
import '../../domain/repositories/credit_score_repository.dart';
import '../error/firebase_error_mapper.dart';

class FirestoreCreditScoreRepository implements CreditScoreRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _history(String uid) =>
      _firestore.collection('users').doc(uid).collection('credit_score_history');

  @override
  Future<Result<void>> saveSnapshot(CreditScoreSnapshot snapshot) =>
      FirebaseErrorMapper.guard(() async {
        // Keyed by month so recomputing within the same month overwrites in
        // place instead of accumulating duplicate docs.
        await _history(_requireUid()).doc(snapshot.monthKey).set({
          'overallScore': snapshot.overallScore,
          'savedAt': Timestamp.fromDate(snapshot.savedAt),
        });
      });

  @override
  Future<Result<List<CreditScoreSnapshot>>> getRecentSnapshots({
    int months = 6,
  }) => FirebaseErrorMapper.guard(() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const <CreditScoreSnapshot>[];

    final snapshot = await _history(uid)
        .orderBy('savedAt', descending: true)
        .limit(months)
        .get();

    final results = <CreditScoreSnapshot>[];
    for (final doc in snapshot.docs) {
      try {
        final data = doc.data();
        results.add(
          CreditScoreSnapshot(
            monthKey: doc.id,
            overallScore: (data['overallScore'] as num?)?.toInt() ?? 0,
            savedAt:
                (data['savedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
          ),
        );
      } catch (_) {
        // Skip a malformed doc rather than fail the whole list.
      }
    }
    return results;
  });

  @override
  Future<Result<void>> saveReferralConsent({
    required int score,
    required String band,
  }) => FirebaseErrorMapper.guard(() async {
    await _firestore
        .collection('users')
        .doc(_requireUid())
        .collection('lender_referrals')
        .add({
          'score': score,
          'band': band,
          'consentedAt': Timestamp.fromDate(DateTime.now()),
        });
  });
}
