import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../domain/entities/category.dart';

enum CategoryStatus { initial, loading, loaded, error }

class CategoryState extends Equatable {
  const CategoryState({
    this.status = CategoryStatus.initial,
    this.categories = const [],
    this.failure,
  });

  final CategoryStatus status;
  final List<CategoryEntity> categories;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;

  CategoryState copyWith({
    CategoryStatus? status,
    List<CategoryEntity>? categories,
    Failure? failure,
  }) {
    return CategoryState(
      status: status ?? this.status,
      categories: categories ?? this.categories,
      failure: failure,
    );
  }

  @override
  List<Object?> get props => [status, categories, failure];
}
