import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../../../core/services/settings_service.dart';
import '../../../domain/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required AuthRepository authRepository,
    required SettingsService settingsService,
  }) : _authRepository = authRepository,
       _settingsService = settingsService,
       super(const AuthState.unknown()) {
    on<AuthUserChanged>(_onUserChanged);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthSignupRequested>(_onSignupRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthForgotPasswordRequested>(_onForgotPasswordRequested);
    on<AuthFinancialProfileUpdated>(_onFinancialProfileUpdated);
    on<AuthResendVerificationRequested>(_onResendVerificationRequested);
    on<AuthProfileUpdated>(_onProfileUpdated);
    on<AuthPreferencesUpdated>(_onPreferencesUpdated);

    _userSubscription = _authRepository.user.listen(
      (user) => add(AuthUserChanged(user)),
    );
  }

  final AuthRepository _authRepository;
  final SettingsService _settingsService;
  StreamSubscription<dynamic>? _userSubscription;

  @override
  Future<void> close() async {
    await _userSubscription?.cancel();
    return super.close();
  }

  Future<void> _onUserChanged(
    AuthUserChanged event,
    Emitter<AuthState> emit,
  ) async {
    // Don't let the stream's 'unauthenticated' emission override a specific
    // success state before the UI has had a chance to navigate.
    if (state.status == AuthStatus.signupSuccess ||
        state.status == AuthStatus.passwordResetSuccess) {
      if (event.user.isEmpty) return;
    }

    emit(
      event.user.isNotEmpty
          ? AuthState.authenticated(event.user)
          : const AuthState.unauthenticated(),
    );
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    switch (await _authRepository.signIn(
      email: event.email,
      password: event.password,
    )) {
      case Ok():
        // Remember the address for next time. The authenticated state is
        // emitted by the user stream.
        await _settingsService.setLastEmail(event.email);
      // Its own branch, so the screen can offer to resend the verification
      // email. This used to be `e.toString().contains('unverified_email')`.
      case Err(failure: EmailNotVerifiedFailure(:final email)):
        emit(AuthState.unverified(email));
      case Err(:final failure):
        emit(AuthState.error(failure));
    }
  }

  Future<void> _onSignupRequested(
    AuthSignupRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    switch (await _authRepository.signUp(
      email: event.email,
      password: event.password,
      fullName: event.fullName,
    )) {
      case Ok():
        await _settingsService.setLastEmail(event.email);
        emit(AuthState.signupSuccess(event.email));
      case Err(:final failure):
        emit(AuthState.error(failure));
    }
  }

  Future<void> _onForgotPasswordRequested(
    AuthForgotPasswordRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    switch (await _authRepository.sendPasswordResetEmail(event.email)) {
      case Ok():
        emit(AuthState.passwordResetSuccess(event.email));
      case Err(:final failure):
        emit(AuthState.error(failure));
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (await _authRepository.signOut() case Err(:final failure)) {
      emit(AuthState.error(failure));
    }
  }

  Future<void> _onFinancialProfileUpdated(
    AuthFinancialProfileUpdated event,
    Emitter<AuthState> emit,
  ) async {
    final result = await _authRepository.updateFinancialProfile(
      monthlyIncomeMinor: event.monthlyIncomeMinor,
      currency: event.currency,
    );
    if (result case Err(:final failure)) {
      emit(AuthState.error(failure));
      return;
    }

    // An optimistic update, so the figure on screen changes the moment the
    // save succeeds. The repository's own stream re-emits the profile the
    // server returned a moment later and overwrites this with the
    // authoritative version, so a value the server adjusted does not stay
    // wrong — this only removes the flicker in between.
    emit(
      AuthState.authenticated(
        state.user.copyWith(
          monthlyIncomeMinor: event.monthlyIncomeMinor,
          currency: event.currency,
        ),
      ),
    );
  }

  /// Saves the user's name through the repository (audit H3/H11): the
  /// profile screen no longer writes to the backend itself.
  Future<void> _onProfileUpdated(
    AuthProfileUpdated event,
    Emitter<AuthState> emit,
  ) async {
    final result = await _authRepository.updateProfile(
      fullName: event.fullName,
      phoneNumber: event.phoneNumber,
      bio: event.bio,
    );
    if (result case Err(:final failure)) {
      emit(AuthState.error(failure));
      return;
    }
    emit(
      AuthState.authenticated(
        state.user.copyWith(
          fullName: event.fullName,
          phoneNumber: event.phoneNumber,
          bio: event.bio,
        ),
      ),
    );
  }

  /// Saves app preferences through the repository (audit H11).
  Future<void> _onPreferencesUpdated(
    AuthPreferencesUpdated event,
    Emitter<AuthState> emit,
  ) async {
    final result = await _authRepository.updatePreferences(
      currency: event.currency,
      autoScanReceipts: event.autoScanReceipts,
      pushNotifications: event.pushNotifications,
      emailReports: event.emailReports,
    );
    if (result case Err(:final failure)) {
      emit(AuthState.error(failure));
      return;
    }
    emit(
      AuthState.authenticated(
        state.user.copyWith(
          currency: event.currency,
          preferences: state.user.preferences.copyWith(
            autoScanReceipts: event.autoScanReceipts,
            pushNotifications: event.pushNotifications,
            emailReports: event.emailReports,
          ),
        ),
      ),
    );
  }

  Future<void> _onResendVerificationRequested(
    AuthResendVerificationRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());

    final result = await _authRepository.resendVerificationEmail(
      email: event.email,
      password: event.password,
    );
    switch (result) {
      case Ok():
        // Stay unverified, but out of the loading state.
        emit(AuthState.unverified(event.email));
      case Err(:final failure):
        emit(AuthState.error(failure));
    }
  }
}
