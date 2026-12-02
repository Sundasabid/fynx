import 'package:equatable/equatable.dart';

class UserEntity extends Equatable {
  final String id;
  final String email;
  final String? displayName;
  final String? phoneNumber;
  final String? photoUrl;
  final double? monthlyIncome;
  final String? currency;
  final int onyxPoints;
  final String subscriptionTier;
  final DateTime? subscriptionExpiresAt;

  const UserEntity({
    required this.id,
    required this.email,
    this.displayName,
    this.phoneNumber,
    this.photoUrl,
    this.monthlyIncome,
    this.currency,
    this.onyxPoints = 0,
    this.subscriptionTier = 'free',
    this.subscriptionExpiresAt,
  });

  static const empty = UserEntity(id: '', email: '', onyxPoints: 0);

  bool get isEmpty => this == UserEntity.empty;
  bool get isNotEmpty => this != UserEntity.empty;

  /// Whether this user currently has paid-tier access. A subscription with a
  /// past `subscriptionExpiresAt` silently reverts to free here — no
  /// separate downgrade job needed to keep this in sync.
  bool get isPremium =>
      subscriptionTier == 'paid' &&
      (subscriptionExpiresAt == null || subscriptionExpiresAt!.isAfter(DateTime.now()));

  UserEntity copyWith({
    String? id,
    String? email,
    String? displayName,
    String? phoneNumber,
    String? photoUrl,
    double? monthlyIncome,
    String? currency,
    int? onyxPoints,
    String? subscriptionTier,
    DateTime? subscriptionExpiresAt,
  }) {
    return UserEntity(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      photoUrl: photoUrl ?? this.photoUrl,
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      currency: currency ?? this.currency,
      onyxPoints: onyxPoints ?? this.onyxPoints,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    email,
    displayName,
    phoneNumber,
    photoUrl,
    monthlyIncome,
    currency,
    onyxPoints,
    subscriptionTier,
    subscriptionExpiresAt,
  ];
}


