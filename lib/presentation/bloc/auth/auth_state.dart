import 'package:equatable/equatable.dart';
import '../../../domain/entities/user.dart';

enum AuthStatus { 
  unknown, 
  authenticated, 
  unauthenticated, 
  loading, 
  error,
  signupSuccess,
  passwordResetSuccess,
  unverified
}

class AuthState extends Equatable {
  final AuthStatus status;
  final UserEntity user;
  final String? errorMessage;
  final String? email; // Useful for passing email back to UI for success screens

  const AuthState._({
    this.status = AuthStatus.unknown,
    this.user = UserEntity.empty,
    this.errorMessage,
    this.email,
  });

  const AuthState.unknown() : this._();

  const AuthState.authenticated(UserEntity user)
    : this._(status: AuthStatus.authenticated, user: user);

  const AuthState.unauthenticated()
    : this._(status: AuthStatus.unauthenticated);

  const AuthState.loading() : this._(status: AuthStatus.loading);

  const AuthState.error(String message)
    : this._(status: AuthStatus.error, errorMessage: message);

  const AuthState.signupSuccess(String email)
    : this._(status: AuthStatus.signupSuccess, email: email);
    
  const AuthState.passwordResetSuccess(String email)
    : this._(status: AuthStatus.passwordResetSuccess, email: email);

  const AuthState.unverified(String email)
    : this._(status: AuthStatus.unverified, email: email);

  @override
  List<Object?> get props => [status, user, errorMessage, email];
}
