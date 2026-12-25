import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/penny_challenge.dart';
import '../../domain/entities/planned_purchase.dart';
import '../../domain/repositories/copilot_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../../core/money/money.dart';

class FirestoreCopilotRepository implements CopilotRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  ///
  /// This used to fall back to the literal uid "anonymous" (audit M6), which
  /// pointed every signed-out read and write at one shared, rules-denied
  /// document instead of saying nobody was signed in.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _collection(String name) =>
      _firestore.collection('users').doc(_requireUid()).collection(name);

  @override
  Future<Result<List<PlannedPurchase>>> getPlannedPurchases() =>
      FirebaseErrorMapper.guard(() async {
        final snapshot = await _collection(
          'planned_purchases',
        ).orderBy(
          'createdAt',
          descending: true,
        ).limit(kBoundedCollectionLimit).get();

        final results = <PlannedPurchase>[];
        for (final doc in snapshot.docs) {
          try {
            final data = doc.data();
            results.add(
              PlannedPurchase(
                id: doc.id,
                name: data['name'] ?? '',
                amountMinor: data['amountMinor'] != null
          ? Money.fromJson(data['amountMinor'])
          : Money.fromLegacyMajor(data['amount']),
                targetDate:
                    (data['targetDate'] as Timestamp?)?.toDate() ??
                    DateTime.now(),
                createdAt:
                    (data['createdAt'] as Timestamp?)?.toDate() ??
                    DateTime.now(),
                aiAdvice: data['aiAdvice'],
                isAiLoading: false,
              ),
            );
          } catch (_) {
            // Skip a malformed doc rather than fail the whole list.
          }
        }
        return results;
      });

  @override
  Future<Result<void>> savePlannedPurchase(PlannedPurchase purchase) =>
      FirebaseErrorMapper.guard(() async {
        await _collection('planned_purchases').doc(purchase.id).set({
          'name': purchase.name,
          'amountMinor': purchase.amountMinor,
          'targetDate': Timestamp.fromDate(purchase.targetDate),
          'createdAt': Timestamp.fromDate(purchase.createdAt),
          'aiAdvice': purchase.aiAdvice,
        });
      });

  @override
  Future<Result<void>> deletePlannedPurchase(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _collection('planned_purchases').doc(id).delete();
      });

  @override
  Future<Result<List<PennyChallenge>>> getChallenges() =>
      FirebaseErrorMapper.guard(() async {
        final snapshot = await _collection(
          'challenges',
        ).orderBy(
          'weekStart',
          descending: true,
        ).limit(kBoundedCollectionLimit).get();

        final results = <PennyChallenge>[];
        for (final doc in snapshot.docs) {
          try {
            final data = doc.data();
            results.add(
              PennyChallenge(
                id: doc.id,
                title: data['title'] ?? '',
                description: data['description'] ?? '',
                weekStart:
                    (data['weekStart'] as Timestamp?)?.toDate() ??
                    DateTime.now(),
                isAccepted: data['isAccepted'] ?? false,
                isCompleted: data['isCompleted'] ?? false,
                completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
                savingsAmountMinor: data['savingsAmountMinor'] != null
          ? Money.fromJson(data['savingsAmountMinor'])
          : Money.fromLegacyMajorOrNull(data['savingsAmount']),
              ),
            );
          } catch (_) {
            // Skip a malformed doc rather than fail the whole list.
          }
        }
        return results;
      });

  /// Creates a challenge in its un-started state.
  ///
  /// `isAccepted`, `isCompleted` and `completedAt` are written as
  /// false/false/null because firestore.rules only accepts a challenge in
  /// that state from a client, and refuses any later client change to them —
  /// `award-onyx-points` owns those transitions (audit H9).
  @override
  Future<Result<void>> saveChallenge(PennyChallenge challenge) =>
      FirebaseErrorMapper.guard(() async {
        await _collection('challenges').doc(challenge.id).set({
          'id': challenge.id,
          'title': challenge.title,
          'description': challenge.description,
          'weekStart': Timestamp.fromDate(challenge.weekStart),
          'isAccepted': challenge.isAccepted,
          'isCompleted': challenge.isCompleted,
          'completedAt': challenge.completedAt != null
              ? Timestamp.fromDate(challenge.completedAt!)
              : null,
          'savingsAmountMinor': challenge.savingsAmountMinor,
        });
      });

  @override
  Future<Result<void>> deleteChallenge(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _collection('challenges').doc(id).delete();
      });
}
