import 'package:equatable/equatable.dart';

class BudgetEntity extends Equatable {
  final String id;
  final String category;

  /// The ceiling for the period, in minor units (paise). See [Money].
  final int limitMinor;

  /// What has been spent against it so far, in minor units.
  final int spentMinor;
  final String period; // 'Monthly' or 'Weekly'

  const BudgetEntity({
    required this.id,
    required this.category,
    required this.limitMinor,
    required this.spentMinor,
    this.period = 'Monthly',
  });

  int get remainingMinor => limitMinor - spentMinor;

  /// 0.0 to 1.0 for the progress bar. The one place a ratio is wanted,
  /// so the one place the division happens — `int / int` is a double in
  /// Dart, and a budget with no limit would otherwise divide by zero.
  double get progress => limitMinor == 0 ? 0 : spentMinor / limitMinor;
  bool get isExceeded => spentMinor > limitMinor;
  bool get isApproaching =>
      spentMinor > (limitMinor * 8) ~/ 10 && spentMinor <= limitMinor;

  BudgetEntity copyWith({
    String? id,
    String? category,
    int? limitMinor,
    int? spentMinor,
    String? period,
  }) {
    return BudgetEntity(
      id: id ?? this.id,
      category: category ?? this.category,
      limitMinor: limitMinor ?? this.limitMinor,
      spentMinor: spentMinor ?? this.spentMinor,
      period: period ?? this.period,
    );
  }

  @override
  List<Object?> get props => [id, category, limitMinor, spentMinor, period];
}
