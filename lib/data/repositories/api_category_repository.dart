import '../../core/error/result.dart';
import '../../domain/entities/category.dart';
import '../../domain/repositories/category_repository.dart';
import '../datasources/category_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/category_dto.dart';

/// [CategoryRepository] over the REST API.
class ApiCategoryRepository implements CategoryRepository {
  const ApiCategoryRepository(this._remote);

  final CategoryRemoteDataSource _remote;

  @override
  Stream<List<CategoryEntity>> getCategories() {
    return _remote
        .watch()
        .map((rows) => [for (final dto in rows) dto.toEntity()])
        // The stream's errors are mapped here too, not only the futures':
        // a bloc's onError must see a Failure, never a DioException, or the
        // rule that nothing above lib/data knows the backend breaks on the
        // one path that does not return a Result.
        .handleError(
          (Object error, StackTrace stackTrace) =>
              Error.throwWithStackTrace(DioErrorMapper.map(error), stackTrace),
        );
  }

  @override
  Future<Result<void>> addCategory(CategoryEntity category) {
    return DioErrorMapper.guard(
      () => _remote.add(CategoryDto.fromEntity(category)),
    );
  }

  @override
  Future<Result<void>> updateCategory(CategoryEntity category) {
    return DioErrorMapper.guard(
      () => _remote.update(CategoryDto.fromEntity(category)),
    );
  }

  @override
  Future<Result<void>> deleteCategory(String id) {
    return DioErrorMapper.guard(() => _remote.remove(id));
  }

  @override
  Future<Result<void>> resetToDefaults() {
    return DioErrorMapper.guard(_remote.resetToDefaults);
  }
}
