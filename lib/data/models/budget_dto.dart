import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/budget.dart';

part 'budget_dto.freezed.dart';
part 'budget_dto.g.dart';

/// A budget as the API sends and receives it.
///
/// `remainingMinor`, `progress`, `isExceeded` and `isApproaching` are not on
/// the wire and must not be: they are derived from `limitMinor` and
/// `spentMinor`, and the entity computes them. Sending them would give the
/// app two sources for one fact, which is the way they end up disagreeing.
@freezed
abstract class BudgetDto with _$BudgetDto {
  const factory BudgetDto({
    required String id,
    required String category,

    /// The ceiling for the period, in paise.
    required int limitMinor,

    /// Spent against it so far, in paise. The server owns this figure: it
    /// moves with every transaction, inside the same database transaction
    /// that writes the row (audit C5).
    required int spentMinor,
    @Default('Monthly') String period,
  }) = _BudgetDto;

  const BudgetDto._();

  factory BudgetDto.fromJson(Map<String, dynamic> json) =>
      _$BudgetDtoFromJson(json);

  BudgetEntity toEntity() => BudgetEntity(
    id: id,
    category: category,
    limitMinor: limitMinor,
    spentMinor: spentMinor,
    period: period,
  );

  factory BudgetDto.fromEntity(BudgetEntity entity) => BudgetDto(
    id: entity.id,
    category: entity.category,
    limitMinor: entity.limitMinor,
    spentMinor: entity.spentMinor,
    period: entity.period,
  );
}
