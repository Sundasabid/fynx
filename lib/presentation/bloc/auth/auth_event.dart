import 'package:equatable/equatable.dart';
import '../../../domain/entities/user.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthUserChanged extends AuthEvent {
  final UserEntity user;
  const AuthUserChanged(this.user);

  @override
  List<Object?> get props => [user];
}

class AuthLoginRequested extends AuthEvent {
  final String email;
  final String password;

  const AuthLoginRequested(this.email, this.password);

  @override
  List<Object?> get props => [email, password];
}

class AuthSignupRequested extends AuthEvent {
  final String email;
  final String password;
  final String fullName;

  const AuthSignupRequested({
    required this.email,
    required this.password,
    required this.fullName,
  });

  @override
  List<Object?> get props => [email, password, fullName];
}

class AuthResendVerificationRequested extends AuthEvent {
  final String email;
  final String password;

  const AuthResendVerificationRequested(this.email, this.password);

  @override
  List<Object?> get props => [email, password];
}

class AuthLogoutRequested extends AuthEvent {}

class AuthForgotPasswordRequested extends AuthEvent {
  final String email;
  const AuthForgotPasswordRequested(this.email);

  @override
  List<Object?> get props => [email];
}

class AuthFinancialProfileUpdated extends AuthEvent {
  /// In minor units (paise). See [Money].
  final int? monthlyIncomeMinor;
  final String? currency;

  const AuthFinancialProfileUpdated({
    this.monthlyIncomeMinor,
    this.currency,
  });

  @override
  List<Object?> get props => [monthlyIncomeMinor, currency];
}

/// Saves the user's own profile fields through the repository (audit H3/H11),
/// replacing the direct Firestore write that `edit_profile_page` used to do.
class AuthProfileUpdated extends AuthEvent {
  final String? fullName;
  final String? phoneNumber;
  final String? bio;

  const AuthProfileUpdated({this.fullName, this.phoneNumber, this.bio});

  @override
  List<Object?> get props => [fullName, phoneNumber, bio];
}

/// Saves app preferences through the repository (audit H11), replacing the
/// direct Firestore write that `settings_page` used to do.
class AuthPreferencesUpdated extends AuthEvent {
  final String? currency;
  final bool? autoScanReceipts;
  final bool? pushNotifications;
  final bool? emailReports;

  const AuthPreferencesUpdated({
    this.currency,
    this.autoScanReceipts,
    this.pushNotifications,
    this.emailReports,
  });

  @override
  List<Object?> get props => [
    currency,
    autoScanReceipts,
    pushNotifications,
    emailReports,
  ];
}
