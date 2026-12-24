import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/subscription.dart';
import '../../domain/repositories/subscription_repository.dart';
import '../error/firebase_error_mapper.dart';

class FirestoreSubscriptionRepository implements SubscriptionRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Uuid _uuid = const Uuid();

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _subscriptions(String uid) =>
      _firestore.collection('users').doc(uid).collection('subscriptions');

  @override
  Future<Result<List<SubscriptionEntity>>> getSubscriptions() =>
      FirebaseErrorMapper.guard(() async {
        final snapshot = await _subscriptions(
          _requireUid(),
        ).limit(kBoundedCollectionLimit).get();

        final results = <SubscriptionEntity>[];
        for (final doc in snapshot.docs) {
          try {
            results.add(SubscriptionEntity.fromMap(doc.data(), doc.id));
          } catch (_) {
            // Skip a malformed doc rather than fail the whole list.
          }
        }
        return results;
      });

  @override
  Future<Result<void>> addSubscription(SubscriptionEntity subscription) =>
      FirebaseErrorMapper.guard(() async {
        final docRef = _subscriptions(
          _requireUid(),
        ).doc(subscription.id.isEmpty ? _uuid.v4() : subscription.id);

        final finalSub = subscription.copyWith(id: docRef.id);
        await docRef.set(finalSub.toMap(), SetOptions(merge: true));
      });

  @override
  Future<Result<void>> updateSubscription(SubscriptionEntity subscription) =>
      FirebaseErrorMapper.guard(() async {
        await _subscriptions(
          _requireUid(),
        ).doc(subscription.id).set(subscription.toMap(), SetOptions(merge: true));
      });

  @override
  Future<Result<void>> deleteSubscription(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _subscriptions(_requireUid()).doc(id).delete();
      });
}
