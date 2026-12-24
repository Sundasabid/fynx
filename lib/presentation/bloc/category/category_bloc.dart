import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../../../data/error/firebase_error_mapper.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/repositories/category_repository.dart';
import 'category_event.dart';
import 'category_state.dart';

class CategoryBloc extends Bloc<CategoryEvent, CategoryState> {
  CategoryBloc({required CategoryRepository categoryRepository})
    : _categoryRepository = categoryRepository,
      super(const CategoryState()) {
    on<LoadCategoriesRequested>(_onLoadCategories);
    on<AddCategoryRequested>(_onAddCategory);
    on<UpdateCategoryRequested>(_onUpdateCategory);
    on<DeleteCategoryRequested>(_onDeleteCategory);
    on<ResetCategoriesRequested>(_onResetCategories);
    on<CategoriesUpdated>(_onCategoriesUpdated);
    on<CategoriesError>(_onCategoriesError);
  }

  final CategoryRepository _categoryRepository;
  StreamSubscription<List<CategoryEntity>>? _categorySubscription;

  /// Cancels the Firestore snapshot listener (audit M1). Without this the
  /// subscription outlives the bloc and keeps delivering.
  @override
  Future<void> close() async {
    await _categorySubscription?.cancel();
    return super.close();
  }

  Future<void> _onLoadCategories(
    LoadCategoriesRequested event,
    Emitter<CategoryState> emit,
  ) async {
    emit(state.copyWith(status: CategoryStatus.loading));
    await _categorySubscription?.cancel();
    _categorySubscription = _categoryRepository.getCategories().listen(
      (categories) => add(CategoriesUpdated(categories)),
      // The stream carries a raw backend error; map it here so state only
      // ever holds a Failure.
      onError: (Object error) =>
          add(CategoriesError(FirebaseErrorMapper.map(error))),
    );
  }

  void _onCategoriesUpdated(
    CategoriesUpdated event,
    Emitter<CategoryState> emit,
  ) {
    emit(
      state.copyWith(
        status: CategoryStatus.loaded,
        categories: event.categories,
      ),
    );
  }

  void _onCategoriesError(CategoriesError event, Emitter<CategoryState> emit) {
    emit(
      state.copyWith(status: CategoryStatus.error, failure: event.failure),
    );
  }

  Future<void> _onAddCategory(
    AddCategoryRequested event,
    Emitter<CategoryState> emit,
  ) => _write(emit, () => _categoryRepository.addCategory(event.category));

  Future<void> _onUpdateCategory(
    UpdateCategoryRequested event,
    Emitter<CategoryState> emit,
  ) => _write(emit, () => _categoryRepository.updateCategory(event.category));

  Future<void> _onDeleteCategory(
    DeleteCategoryRequested event,
    Emitter<CategoryState> emit,
  ) => _write(emit, () => _categoryRepository.deleteCategory(event.id));

  Future<void> _onResetCategories(
    ResetCategoriesRequested event,
    Emitter<CategoryState> emit,
  ) => _write(emit, _categoryRepository.resetToDefaults);

  /// The live stream delivers the new list, so a successful write emits
  /// nothing here; only a failure changes state.
  Future<void> _write(
    Emitter<CategoryState> emit,
    Future<Result<void>> Function() write,
  ) async {
    if (await write() case Err(:final Failure failure)) {
      emit(state.copyWith(status: CategoryStatus.error, failure: failure));
    }
  }
}
