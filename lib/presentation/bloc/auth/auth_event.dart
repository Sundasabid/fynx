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
  final double? monthlyIncome;
  final String? currency;

  const AuthFinancialProfileUpdated({this.monthlyIncome, this.currency});

  @override
  List<Object?> get props => [monthlyIncome, currency];
}

/// Saves the user's own profile fields through the repository (audit H3/H11),
/// replacing the direct Firestore write that `edit_profile_page` used to do.
class AuthProfileUpdated extends AuthEvent {
  final String fullName;

  const AuthProfileUpdated({required this.fullName});

  @override
  List<Object?> get props => [fullName];
}

/// Saves app preferences through the repository (audit H11), replacing the
/// direct Firestore write that `settings_page` used to do.
class AuthPreferencesUpdated extends AuthEvent {
  final String currency;

  const AuthPreferencesUpdated({required this.currency});

  @override
  List<Object?> get props => [currency];
}
