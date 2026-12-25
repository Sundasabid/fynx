import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/user.dart';

part 'user_dto.freezed.dart';
part 'user_dto.g.dart';

/// The signed-in user as `GET /me` sends them.
///
/// Every mutating `/me` endpoint returns this same shape, so a write can
/// push the new profile straight to the user stream instead of following
/// itself with a GET.
@freezed
abstract class UserDto with _$UserDto {
  const factory UserDto({
    required String id,
    required String email,
    String? fullName,
    String? phoneNumber,
    String? photoUrl,
    String? bio,

    /// What they said they earn a month, in paise. Null until onboarding
    /// asks — which is different from zero, and the app shows it differently.
    int? monthlyIncomeMinor,
    String? currency,
    @Default(0) int onyxPoints,

    /// Server-owned. The client never sends a point total: the server
    /// decides the value and makes the challenge's state change in the same
    /// database transaction (audit H9).
    @Default(UserPreferencesDto()) UserPreferencesDto preferences,
  }) = _UserDto;

  const UserDto._();

  factory UserDto.fromJson(Map<String, dynamic> json) =>
      _$UserDtoFromJson(json);

  UserEntity toEntity() => UserEntity(
    id: id,
    email: email,
    fullName: fullName,
    phoneNumber: phoneNumber,
    photoUrl: photoUrl,
    bio: bio,
    monthlyIncomeMinor: monthlyIncomeMinor,
    currency: currency,
    onyxPoints: onyxPoints,
    preferences: preferences.toEntity(),
  );
}

/// The switches on the settings screen.
///
/// Part of the user, so the settings screen reads them from auth state
/// rather than fetching the profile for itself (audit H11).
@freezed
abstract class UserPreferencesDto with _$UserPreferencesDto {
  const factory UserPreferencesDto({
    @Default(true) bool autoScanReceipts,
    @Default(true) bool pushNotifications,
    @Default(false) bool emailReports,
  }) = _UserPreferencesDto;

  const UserPreferencesDto._();

  factory UserPreferencesDto.fromJson(Map<String, dynamic> json) =>
      _$UserPreferencesDtoFromJson(json);

  UserPreferences toEntity() => UserPreferences(
    autoScanReceipts: autoScanReceipts,
    pushNotifications: pushNotifications,
    emailReports: emailReports,
  );
}
