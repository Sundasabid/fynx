// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'credit_score_snapshot_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CreditScoreSnapshotDto _$CreditScoreSnapshotDtoFromJson(
  Map<String, dynamic> json,
) => _CreditScoreSnapshotDto(
  monthKey: json['monthKey'] as String,
  overallScore: (json['overallScore'] as num).toInt(),
  savedAt: DateTime.parse(json['savedAt'] as String),
);

Map<String, dynamic> _$CreditScoreSnapshotDtoToJson(
  _CreditScoreSnapshotDto instance,
) => <String, dynamic>{
  'monthKey': instance.monthKey,
  'overallScore': instance.overallScore,
  'savedAt': instance.savedAt.toIso8601String(),
};
