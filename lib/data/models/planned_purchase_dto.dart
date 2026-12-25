import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/planned_purchase.dart';

part 'planned_purchase_dto.freezed.dart';
part 'planned_purchase_dto.g.dart';

/// Something the user is saving towards, as the API sends it.
@freezed
abstract class PlannedPurchaseDto with _$PlannedPurchaseDto {
  const factory PlannedPurchaseDto({
    required String id,
    required String name,

    /// What it costs, in paise.
    required int amountMinor,
    required DateTime targetDate,
    required DateTime createdAt,

    /// What the co-pilot said about affording it. Stored so the screen does
    /// not pay for the same answer twice.
    String? aiAdvice,
  }) = _PlannedPurchaseDto;

  const PlannedPurchaseDto._();

  factory PlannedPurchaseDto.fromJson(Map<String, dynamic> json) =>
      _$PlannedPurchaseDtoFromJson(json);

  /// `isAiLoading` is not on the wire and must not be: it is this screen's
  /// own spinner, true for as long as a request is in flight, and storing it
  /// would leave a purchase stuck loading for ever if the app closed
  /// mid-request.
  PlannedPurchase toEntity() => PlannedPurchase(
    id: id,
    name: name,
    amountMinor: amountMinor,
    targetDate: targetDate.toUtc(),
    createdAt: createdAt.toUtc(),
    aiAdvice: aiAdvice,
  );

  factory PlannedPurchaseDto.fromEntity(PlannedPurchase entity) =>
      PlannedPurchaseDto(
        id: entity.id,
        name: entity.name,
        amountMinor: entity.amountMinor,
        targetDate: entity.targetDate.toUtc(),
        createdAt: entity.createdAt.toUtc(),
        aiAdvice: entity.aiAdvice,
      );
}
