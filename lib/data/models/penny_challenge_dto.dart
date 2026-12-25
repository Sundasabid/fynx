import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/penny_challenge.dart';

part 'penny_challenge_dto.freezed.dart';
part 'penny_challenge_dto.g.dart';

/// A weekly challenge, as the API sends it.
///
/// `isAccepted` and `isCompleted` are **server-owned** (audit H9). They are
/// read here and never written: they change only through
/// `POST /me/onyx-points`, which makes the state change and awards the
/// points in one database transaction. A client that could set them could
/// grant itself the reward without doing the thing.
@freezed
abstract class PennyChallengeDto with _$PennyChallengeDto {
  const factory PennyChallengeDto({
    required String id,
    required String title,
    required String description,

    /// The Monday the challenge belongs to, UTC.
    required DateTime weekStart,
    @Default(false) bool isAccepted,
    @Default(false) bool isCompleted,
    DateTime? completedAt,

    /// What completing it saved, in paise.
    int? savingsAmountMinor,
  }) = _PennyChallengeDto;

  const PennyChallengeDto._();

  factory PennyChallengeDto.fromJson(Map<String, dynamic> json) =>
      _$PennyChallengeDtoFromJson(json);

  PennyChallenge toEntity() => PennyChallenge(
    id: id,
    title: title,
    description: description,
    weekStart: weekStart.toUtc(),
    isAccepted: isAccepted,
    isCompleted: isCompleted,
    completedAt: completedAt?.toUtc(),
    savingsAmountMinor: savingsAmountMinor,
  );

  /// The body for a write: the fields the client owns, and only those.
  ///
  /// The server rejects `isAccepted` and `isCompleted` on this path, so
  /// leaving them out is not politeness — sending them would be a 4xx.
  Map<String, Object?> toWriteJson() => {
    'id': id,
    'title': title,
    'description': description,
    'weekStart': weekStart.toUtc().toIso8601String(),
    if (savingsAmountMinor != null) 'savingsAmountMinor': savingsAmountMinor,
  };

  factory PennyChallengeDto.fromEntity(PennyChallenge entity) =>
      PennyChallengeDto(
        id: entity.id,
        title: entity.title,
        description: entity.description,
        weekStart: entity.weekStart.toUtc(),
        isAccepted: entity.isAccepted,
        isCompleted: entity.isCompleted,
        completedAt: entity.completedAt?.toUtc(),
        savingsAmountMinor: entity.savingsAmountMinor,
      );
}
