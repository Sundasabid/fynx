import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/credit_score.dart';

part 'credit_score_snapshot_dto.freezed.dart';
part 'credit_score_snapshot_dto.g.dart';

/// One month's score, as the API stores it.
///
/// Only the score is kept, not the factors behind it: the factors are
/// recomputed from the ledger whenever the screen opens, and a stored copy
/// would be a second version of the same fact going stale.
@freezed
abstract class CreditScoreSnapshotDto with _$CreditScoreSnapshotDto {
  const factory CreditScoreSnapshotDto({
    /// `yyyy-MM`. The upsert key, so recalculating a month replaces its
    /// snapshot instead of adding another.
    required String monthKey,
    required int overallScore,
    required DateTime savedAt,
  }) = _CreditScoreSnapshotDto;

  const CreditScoreSnapshotDto._();

  factory CreditScoreSnapshotDto.fromJson(Map<String, dynamic> json) =>
      _$CreditScoreSnapshotDtoFromJson(json);

  CreditScoreSnapshot toEntity() => CreditScoreSnapshot(
    monthKey: monthKey,
    overallScore: overallScore,
    savedAt: savedAt.toUtc(),
  );

  factory CreditScoreSnapshotDto.fromEntity(CreditScoreSnapshot entity) =>
      CreditScoreSnapshotDto(
        monthKey: entity.monthKey,
        overallScore: entity.overallScore,
        savedAt: entity.savedAt.toUtc(),
      );
}
