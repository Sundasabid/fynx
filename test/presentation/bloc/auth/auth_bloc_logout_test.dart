// Audit reference: SECURITY_AUDIT.md — Section 3 (Logout).
//
// Verifies that AuthBloc actually transitions to `unauthenticated` when
// AuthLogoutRequested is fired (the state the root MaterialApp/BlocBuilder in
// main.dart relies on to swap the authenticated app shell out for the login
// screen). This is a regression guard for the logout flow itself — it does
// NOT cover the navigator-stack-clearing gap documented in the audit (see
// the widget test in
// test/presentation/pages/settings/logout_navigation_test.dart for that).
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/domain/repositories/auth_repository.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';

class MockSettingsService extends Mock implements SettingsService {}

/// Minimal hand-written fake so the test controls exactly when the user
/// stream emits, without pulling in real Firebase/Firestore.
class FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<UserEntity>.broadcast();

  void emitUser(UserEntity u) => _controller.add(u);

  @override
  Stream<UserEntity> get user => _controller.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    emitUser(const UserEntity(id: 'uid-1', email: 'user@example.com'));
  }

  @override
  Future<void> signOut() async {
    emitUser(UserEntity.empty);
  }

  @override
  Future<UserEntity> signUp({
    required String email,
    required String password,
    required String fullName,
  }) => throw UnimplementedError();

  @override
  Future<void> updateFinancialProfile({double? monthlyIncome, String? currency}) =>
      throw UnimplementedError();

  @override
  Future<void> awardOnyxPoints({required String reason, required String challengeId}) =>
      throw UnimplementedError();

  @override
  Future<void> revokeAllSessions() => throw UnimplementedError();

  @override
  Future<void> updateEmail({required String newEmail, required String password}) =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail(String email) => throw UnimplementedError();

  @override
  Future<void> resendVerificationEmail({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  void dispose() => _controller.close();
}

void main() {
  late FakeAuthRepository fakeRepo;
  late MockSettingsService mockSettings;

  setUp(() {
    fakeRepo = FakeAuthRepository();
    mockSettings = MockSettingsService();
    when(() => mockSettings.setLastEmail(any())).thenAnswer((_) async {});
  });

  tearDown(() => fakeRepo.dispose());

  blocTest<AuthBloc, AuthState>(
    'transitions authenticated -> unauthenticated when AuthLogoutRequested fires',
    build: () => AuthBloc(authRepository: fakeRepo, settingsService: mockSettings),
    act: (bloc) async {
      bloc.add(const AuthLoginRequested('user@example.com', 'Password1!'));
      await Future.delayed(const Duration(milliseconds: 20));
      bloc.add(AuthLogoutRequested());
    },
    expect: () => [
      const AuthState.loading(),
      isA<AuthState>().having((s) => s.status, 'status', AuthStatus.authenticated),
      isA<AuthState>().having((s) => s.status, 'status', AuthStatus.unauthenticated),
    ],
  );
}
