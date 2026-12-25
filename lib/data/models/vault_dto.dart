import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/vault.dart';

part 'vault_dto.freezed.dart';
part 'vault_dto.g.dart';

/// A savings vault as the API sends and receives it.
@freezed
abstract class VaultDto with _$VaultDto {
  const factory VaultDto({
    required String id,
    required String name,

    /// Both in paise.
    required int targetAmountMinor,
    required int savedAmountMinor,
    required String colorHex,
    required String iconName,

    /// UTC. Used for the "newest first" order, so it is the server's sort
    /// key as well as something the app shows.
    required DateTime createdAt,
  }) = _VaultDto;

  const VaultDto._();

  factory VaultDto.fromJson(Map<String, dynamic> json) =>
      _$VaultDtoFromJson(json);

  VaultEntity toEntity() => VaultEntity(
    id: id,
    name: name,
    targetAmountMinor: targetAmountMinor,
    savedAmountMinor: savedAmountMinor,
    colorHex: colorHex,
    iconName: iconName,
    createdAt: createdAt.toUtc(),
  );

  factory VaultDto.fromEntity(VaultEntity entity) => VaultDto(
    id: entity.id,
    name: entity.name,
    targetAmountMinor: entity.targetAmountMinor,
    savedAmountMinor: entity.savedAmountMinor,
    colorHex: entity.colorHex,
    iconName: entity.iconName,
    createdAt: entity.createdAt.toUtc(),
  );
}
