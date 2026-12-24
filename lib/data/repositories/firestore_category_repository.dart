import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/category.dart';
import '../../domain/repositories/category_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../models/category_model.dart';

class FirestoreCategoryRepository implements CategoryRepository {
  FirestoreCategoryRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err` and the
  /// category stream surfaces as a stream error.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) throw const UnauthorizedFailure();
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _categoriesCollection =>
      _firestore.collection('users').doc(_requireUid()).collection('categories');

  /// Emits the live category list, erroring rather than yielding `[]` when
  /// nobody is signed in — `CategoryBloc` maps that error to a `Failure`.
  @override
  Stream<List<CategoryEntity>> getCategories() async* {
    final collection = _categoriesCollection;

    // Seed the defaults the first time this user opens the app. A failure
    // here is not fatal: the stream below still reports whatever is there.
    try {
      final existing = await collection.limit(1).get();
      if (existing.docs.isEmpty) await _seedDefaultCategories();
    } catch (_) {
      // Fall through to the stream.
    }

    yield* collection.limit(kBoundedCollectionLimit).snapshots().map(
      (snapshot) =>
          snapshot.docs.map(CategoryModel.fromSnapshot).toList(growable: false),
    );
  }

  Future<void> _seedDefaultCategories() async {
    final collection = _categoriesCollection;
    final batch = _firestore.batch();
    for (final category in CategoryEntity.defaultCategories) {
      batch.set(
        collection.doc(),
        CategoryModel.fromEntity(category).toDocument(),
      );
    }
    await batch.commit();
  }

  @override
  Future<Result<void>> addCategory(CategoryEntity category) =>
      FirebaseErrorMapper.guard(() async {
        await _categoriesCollection.add(
          CategoryModel.fromEntity(category).toDocument(),
        );
      });

  @override
  Future<Result<void>> updateCategory(CategoryEntity category) =>
      FirebaseErrorMapper.guard(() async {
        await _categoriesCollection
            .doc(category.id)
            .update(CategoryModel.fromEntity(category).toDocument());
      });

  @override
  Future<Result<void>> deleteCategory(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _categoriesCollection.doc(id).delete();
      });

  @override
  Future<Result<void>> resetToDefaults() =>
      FirebaseErrorMapper.guard(() async {
        final collection = _categoriesCollection;
        final snapshot = await collection.get();
        final batch = _firestore.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        await _seedDefaultCategories();
      });
}
