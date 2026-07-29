import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../core/services/settings_service.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;
  final SettingsService _settingsService;
  StreamSubscription<dynamic>? _userSubscription;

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

    // Listen to the user stream from the repository
    _userSubscription = _authRepository.user.listen(
      (user) => add(AuthUserChanged(user)),
    );
  }

  Future<void> _onUserChanged(
    AuthUserChanged event,
    Emitter<AuthState> emit,
  ) async {
    // If the state is already a specific success state (like signupSuccess), 
    // we don't want the stream's 'unauthenticated' emission to instantly override it 
    // before the UI has a chance to navigate.
    if (state.status == AuthStatus.signupSuccess || state.status == AuthStatus.passwordResetSuccess) {
      if (event.user.isEmpty) return; // Ignore the signOut emission that happens during these flows
    }

    emit(
      event.user.isNotEmpty
          ? AuthState.authenticated(event.user)
          : const AuthState.unauthenticated(),
    );
  }

  @override
  Future<void> close() {
    _userSubscription?.cancel();
    return super.close();
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      await _authRepository.signIn(
        email: event.email,
        password: event.password,
      );
      // Persist email on success for convenience
      await _settingsService.setLastEmail(event.email);
      // Success state will be emitted by the user stream
    } catch (e) {
      if (e.toString().contains('unverified_email')) {
        emit(AuthState.unverified(event.email));
      } else {
        // The exception thrown by the repository is already user-friendly
        emit(AuthState.error(e.toString().replaceAll('Exception: ', '')));
      }
    }
  }

  Future<void> _onSignupRequested(
    AuthSignupRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      await _authRepository.signUp(
        email: event.email,
        password: event.password,
        fullName: event.fullName,
      );
      // Persist email on success
      await _settingsService.setLastEmail(event.email);
      
      // Emit success so the UI can navigate to the Verification screen
      emit(AuthState.signupSuccess(event.email));
    } catch (e) {
      emit(AuthState.error(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> _onForgotPasswordRequested(
    AuthForgotPasswordRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      await _authRepository.sendPasswordResetEmail(event.email);
      emit(AuthState.passwordResetSuccess(event.email));
    } catch (e) {
      emit(AuthState.error(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _authRepository.signOut();
  }

  Future<void> _onFinancialProfileUpdated(
    AuthFinancialProfileUpdated event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.updateFinancialProfile(
        monthlyIncome: event.monthlyIncome,
        currency: event.currency,
      );
      // The `user` stream only re-emits on Firebase Auth state changes, not
      // on this Firestore write, so every screen reading state.user.currency
      // would otherwise keep showing the old value until the next
      // sign-in. Patch the bloc's own state immediately so the change shows
      // up app-wide right away.
      emit(
        AuthState.authenticated(
          state.user.copyWith(
            monthlyIncome: event.monthlyIncome,
            currency: event.currency,
          ),
        ),
      );
    } catch (e) {
      emit(AuthState.error(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> _onResendVerificationRequested(
    AuthResendVerificationRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.loading());
    try {
      await _authRepository.resendVerificationEmail(
        email: event.email,
        password: event.password,
      );
      // Stay in unverified state but maybe show success?
      // Re-emit unverified so UI knows it's done loading
      emit(AuthState.unverified(event.email));
    } catch (e) {
      emit(AuthState.error(e.toString().replaceAll('Exception: ', '')));
    }
  }
}
