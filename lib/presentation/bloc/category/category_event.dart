import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../domain/entities/category.dart';

abstract class CategoryEvent extends Equatable {
  const CategoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadCategoriesRequested extends CategoryEvent {}

class AddCategoryRequested extends CategoryEvent {
  final CategoryEntity category;
  const AddCategoryRequested(this.category);
  @override
  List<Object?> get props => [category];
}

class UpdateCategoryRequested extends CategoryEvent {
  final CategoryEntity category;
  const UpdateCategoryRequested(this.category);
  @override
  List<Object?> get props => [category];
}

class DeleteCategoryRequested extends CategoryEvent {
  final String id;
  const DeleteCategoryRequested(this.id);
  @override
  List<Object?> get props => [id];
}

class ResetCategoriesRequested extends CategoryEvent {}

class CategoriesUpdated extends CategoryEvent {
  final List<CategoryEntity> categories;
  const CategoriesUpdated(this.categories);
  @override
  List<Object?> get props => [categories];
}

/// A failure arriving from the category stream, already mapped by the data
/// layer — never raw exception text (audit H2).
class CategoriesError extends CategoryEvent {
  final Failure failure;
  const CategoriesError(this.failure);
  @override
  List<Object?> get props => [failure];
}
