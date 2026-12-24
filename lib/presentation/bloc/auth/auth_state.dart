import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../domain/entities/user.dart';

enum AuthStatus {
  unknown,
  authenticated,
  unauthenticated,
  loading,
  error,
  signupSuccess,
  passwordResetSuccess,
  unverified,
}

class AuthState extends Equatable {
  const AuthState._({
    this.status = AuthStatus.unknown,
    this.user = UserEntity.empty,
    this.failure,
    this.email,
  });

  const AuthState.unknown() : this._();

  const AuthState.authenticated(UserEntity user)
    : this._(status: AuthStatus.authenticated, user: user);

  const AuthState.unauthenticated()
    : this._(status: AuthStatus.unauthenticated);

  const AuthState.loading() : this._(status: AuthStatus.loading);

  const AuthState.error(Failure failure)
    : this._(status: AuthStatus.error, failure: failure);

  const AuthState.signupSuccess(String email)
    : this._(status: AuthStatus.signupSuccess, email: email);

  const AuthState.passwordResetSuccess(String email)
    : this._(status: AuthStatus.passwordResetSuccess, email: email);

  const AuthState.unverified(String email)
    : this._(status: AuthStatus.unverified, email: email);

  final AuthStatus status;
  final UserEntity user;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// Carries the address back to the UI for the success screens.
  final String? email;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2). This used to be
  /// `e.toString().replaceAll('Exception: ', '')`.
  String? get errorMessage => failure?.userMessage;

  /// Per-field messages for a form, when the failure carries them.
  Map<String, List<String>> get fieldErrors => switch (failure) {
    ValidationFailure(:final fieldErrors) => fieldErrors,
    _ => const {},
  };

  @override
  List<Object?> get props => [status, user, failure, email];
}
