import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/subscription.dart';

part 'subscription_dto.freezed.dart';
part 'subscription_dto.g.dart';

/// A recurring bill as the API sends and receives it.
@freezed
abstract class SubscriptionDto with _$SubscriptionDto {
  const factory SubscriptionDto({
    required String id,
    required String name,

    /// What it bills each cycle, in paise. Not normalised to a month here:
    /// the radar screen does that where it needs it, so the stored figure
    /// stays the one on the bill.
    required int amountMinor,

    /// UTC.
    required DateTime nextDueDate,
    @JsonKey(fromJson: _cycleFromJson, toJson: _cycleToJson)
    required BillingCycle cycle,
    required String category,
  }) = _SubscriptionDto;

  const SubscriptionDto._();

  factory SubscriptionDto.fromJson(Map<String, dynamic> json) =>
      _$SubscriptionDtoFromJson(json);

  SubscriptionEntity toEntity() => SubscriptionEntity(
    id: id,
    name: name,
    amountMinor: amountMinor,
    nextDueDate: nextDueDate.toUtc(),
    cycle: cycle,
    category: category,
  );

  factory SubscriptionDto.fromEntity(SubscriptionEntity entity) =>
      SubscriptionDto(
        id: entity.id,
        name: entity.name,
        amountMinor: entity.amountMinor,
        nextDueDate: entity.nextDueDate.toUtc(),
        cycle: entity.cycle,
        category: entity.category,
      );
}

/// `weekly` / `monthly` / `yearly` (BACKEND_CONTRACT.md §1.6).
String _cycleToJson(BillingCycle cycle) => cycle.name;

/// Strict. Reading a yearly bill as monthly would overstate what someone
/// spends by twelve times, on a screen whose whole job is that figure.
BillingCycle _cycleFromJson(Object? raw) {
  for (final value in BillingCycle.values) {
    if (value.name == raw) return value;
  }
  throw ServerFailure(debugDetail: 'unknown billing cycle: $raw');
}
