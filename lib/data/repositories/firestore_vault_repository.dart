import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/vault.dart';
import '../../domain/repositories/vault_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../../core/money/money.dart';

class FirestoreVaultRepository implements VaultRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _vaults(String uid) =>
      _firestore.collection('users').doc(uid).collection('vaults');

  @override
  Future<Result<List<VaultEntity>>> getVaults() =>
      FirebaseErrorMapper.guard(() async {
        final snapshot = await _vaults(
          _requireUid(),
        ).orderBy(
          'createdAt',
          descending: true,
        ).limit(kBoundedCollectionLimit).get();

        final results = <VaultEntity>[];
        for (final doc in snapshot.docs) {
          try {
            final data = doc.data();
            results.add(
              VaultEntity(
                id: doc.id,
                name: data['name'] ?? 'Vault',
                targetAmountMinor: data['targetAmountMinor'] != null
          ? Money.fromJson(data['targetAmountMinor'])
          : Money.fromLegacyMajor(data['targetAmount']),
                savedAmountMinor: data['savedAmountMinor'] != null
          ? Money.fromJson(data['savedAmountMinor'])
          : Money.fromLegacyMajor(data['savedAmount']),
                colorHex: data['colorHex'] ?? '0xFF2196F3',
                iconName: data['iconName'] ?? 'savings',
                createdAt:
                    (data['createdAt'] as Timestamp?)?.toDate() ??
                    DateTime.now(),
              ),
            );
          } catch (_) {
            // Skip a malformed doc rather than fail the whole list.
          }
        }
        return results;
      });

  @override
  Future<Result<void>> addVault(VaultEntity vault) =>
      FirebaseErrorMapper.guard(() async {
        final collection = _vaults(_requireUid());
        final ref = vault.id.isEmpty
            ? collection.doc()
            : collection.doc(vault.id);
        await ref.set({
          'name': vault.name,
          'targetAmountMinor': vault.targetAmountMinor,
          'savedAmountMinor': vault.savedAmountMinor,
          'colorHex': vault.colorHex,
          'iconName': vault.iconName,
          'createdAt': Timestamp.fromDate(vault.createdAt),
        });
      });

  @override
  Future<Result<void>> updateVault(VaultEntity vault) =>
      FirebaseErrorMapper.guard(() async {
        await _vaults(_requireUid()).doc(vault.id).update({
          'name': vault.name,
          'targetAmountMinor': vault.targetAmountMinor,
          'savedAmountMinor': vault.savedAmountMinor,
          'colorHex': vault.colorHex,
          'iconName': vault.iconName,
        });
      });

  @override
  Future<Result<void>> deleteVault(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _vaults(_requireUid()).doc(id).delete();
      });
}
