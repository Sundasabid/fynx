import 'package:equatable/equatable.dart';

class VaultEntity extends Equatable {
  final String id;
  final String name;
  /// Both in minor units (paise). See [Money].
  final int targetAmountMinor;
  final int savedAmountMinor;
  final String colorHex;
  final String iconName;
  final DateTime createdAt;

  const VaultEntity({
    required this.id,
    required this.name,
    required this.targetAmountMinor,
    required this.savedAmountMinor,
    required this.colorHex,
    required this.iconName,
    required this.createdAt,
  });

  VaultEntity copyWith({
    String? id,
    String? name,
    int? targetAmountMinor,
    int? savedAmountMinor,
    String? colorHex,
    String? iconName,
    DateTime? createdAt,
  }) {
    return VaultEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      targetAmountMinor: targetAmountMinor ?? this.targetAmountMinor,
      savedAmountMinor: savedAmountMinor ?? this.savedAmountMinor,
      colorHex: colorHex ?? this.colorHex,
      iconName: iconName ?? this.iconName,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        targetAmountMinor,
        savedAmountMinor,
        colorHex,
        iconName,
        createdAt,
      ];
}
