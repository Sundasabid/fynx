import 'package:equatable/equatable.dart';

/// The signed-in user: their account, their profile and their preferences.
///
/// The name is `fullName`, one name for one thing. It used to be written as
/// `displayName` by the profile screen and read as `fullName` by the
/// repository, so a saved name never came back (audit H3).
class UserEntity extends Equatable {
  final String id;
  final String email;
  final String? fullName;
  final String? phoneNumber;
  final String? photoUrl;
  final String? bio;

  /// What they say they earn a month, in minor units (paise).
  final int? monthlyIncomeMinor;
  final String? currency;
  final int onyxPoints;
  final UserPreferences preferences;

  const UserEntity({
    required this.id,
    required this.email,
    this.fullName,
    this.phoneNumber,
    this.photoUrl,
    this.bio,
    this.monthlyIncomeMinor,
    this.currency,
    this.onyxPoints = 0,
    this.preferences = const UserPreferences(),
  });

  static const empty = UserEntity(id: '', email: '', onyxPoints: 0);

  bool get isEmpty => this == UserEntity.empty;
  bool get isNotEmpty => this != UserEntity.empty;

  UserEntity copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phoneNumber,
    String? photoUrl,
    String? bio,
    int? monthlyIncomeMinor,
    String? currency,
    int? onyxPoints,
    UserPreferences? preferences,
  }) {
    return UserEntity(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      photoUrl: photoUrl ?? this.photoUrl,
      bio: bio ?? this.bio,
      monthlyIncomeMinor: monthlyIncomeMinor ?? this.monthlyIncomeMinor,
      currency: currency ?? this.currency,
      onyxPoints: onyxPoints ?? this.onyxPoints,
      preferences: preferences ?? this.preferences,
    );
  }

  @override
  List<Object?> get props => [
    id,
    email,
    fullName,
    phoneNumber,
    photoUrl,
    bio,
    monthlyIncomeMinor,
    currency,
    onyxPoints,
    preferences,
  ];
}

/// The switches on the settings screen.
///
/// Part of the user, so the settings screen reads them from auth state
/// rather than fetching the user document itself (audit H11).
class UserPreferences extends Equatable {
  const UserPreferences({
    this.autoScanReceipts = true,
    this.pushNotifications = true,
    this.emailReports = false,
  });

  final bool autoScanReceipts;
  final bool pushNotifications;
  final bool emailReports;

  UserPreferences copyWith({
    bool? autoScanReceipts,
    bool? pushNotifications,
    bool? emailReports,
  }) {
    return UserPreferences(
      autoScanReceipts: autoScanReceipts ?? this.autoScanReceipts,
      pushNotifications: pushNotifications ?? this.pushNotifications,
      emailReports: emailReports ?? this.emailReports,
    );
  }

  @override
  List<Object?> get props => [
    autoScanReceipts,
    pushNotifications,
    emailReports,
  ];
}
