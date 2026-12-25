// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'penny_challenge_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PennyChallengeDto _$PennyChallengeDtoFromJson(Map<String, dynamic> json) =>
    _PennyChallengeDto(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      weekStart: DateTime.parse(json['weekStart'] as String),
      isAccepted: json['isAccepted'] as bool? ?? false,
      isCompleted: json['isCompleted'] as bool? ?? false,
      completedAt: json['completedAt'] == null
          ? null
          : DateTime.parse(json['completedAt'] as String),
      savingsAmountMinor: (json['savingsAmountMinor'] as num?)?.toInt(),
    );

Map<String, dynamic> _$PennyChallengeDtoToJson(_PennyChallengeDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'description': instance.description,
      'weekStart': instance.weekStart.toIso8601String(),
      'isAccepted': instance.isAccepted,
      'isCompleted': instance.isCompleted,
      'completedAt': instance.completedAt?.toIso8601String(),
      'savingsAmountMinor': instance.savingsAmountMinor,
    };
