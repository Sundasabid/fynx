import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/budget.dart';
import '../../domain/repositories/budget_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../../core/money/money.dart';

class FirestoreBudgetRepository implements BudgetRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _budgets(String uid) =>
      _firestore.collection('users').doc(uid).collection('budgets');

  @override
  Future<Result<List<BudgetEntity>>> getBudgets() =>
      FirebaseErrorMapper.guard(() async {
        final snapshot = await _budgets(
          _requireUid(),
        ).limit(kBoundedCollectionLimit).get();

        final results = <BudgetEntity>[];
        for (final doc in snapshot.docs) {
          try {
            final data = doc.data();
            results.add(
              BudgetEntity(
                id: doc.id,
                category: data['category'] ?? '',
                limitMinor: data['limitMinor'] != null
          ? Money.fromJson(data['limitMinor'])
          : Money.fromLegacyMajor(data['limit']),
                spentMinor: data['spentMinor'] != null
          ? Money.fromJson(data['spentMinor'])
          : Money.fromLegacyMajor(data['spent']),
                period: data['period'] ?? 'Monthly',
              ),
            );
          } catch (_) {
            // Skip a malformed doc rather than fail the whole list.
          }
        }
        return results;
      });

  @override
  Future<Result<void>> saveBudget(BudgetEntity budget) =>
      FirebaseErrorMapper.guard(() async {
        final collection = _budgets(_requireUid());
        final ref = budget.id.isEmpty
            ? collection.doc()
            : collection.doc(budget.id);
        await ref.set({
          'category': budget.category,
          'limitMinor': budget.limitMinor,
          'spentMinor': budget.spentMinor,
          'period': budget.period,
        }, SetOptions(merge: true));
      });

  @override
  Future<Result<void>> updateSpentAmount(String category, int amountMinor) =>
      FirebaseErrorMapper.guard(() async {
        final query = await _budgets(_requireUid())
            .where('category', isEqualTo: category)
            .limit(1)
            .get();

        if (query.docs.isEmpty) return;
        await query.docs.first.reference.update({
          'spentMinor': FieldValue.increment(amountMinor),
        });
      });

  @override
  Future<Result<void>> deleteBudget(String budgetId) =>
      FirebaseErrorMapper.guard(() async {
        await _budgets(_requireUid()).doc(budgetId).delete();
      });
}
