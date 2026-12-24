import '../../core/error/result.dart';
import '../entities/category.dart';

abstract class CategoryRepository {
  /// Live category list.
  ///
  /// A stream cannot return a [Result] per emission without the UI having to
  /// unwrap every tick, so failures arrive as a stream error and the bloc
  /// maps them with its `onError` handler.
  Stream<List<CategoryEntity>> getCategories();

  Future<Result<void>> addCategory(CategoryEntity category);
  Future<Result<void>> updateCategory(CategoryEntity category);
  Future<Result<void>> deleteCategory(String id);
  Future<Result<void>> resetToDefaults();
}
