// Regression test: changing currency from Profile wasn't reflected anywhere
// else in the app. Root cause: AuthRepositoryImpl.user only re-emits on
// Firebase Auth state changes, not on the Firestore write that
// updateFinancialProfile performs, so every screen reading
// AuthBloc.state.user.currency kept showing the stale value. Fixed in
// auth_bloc.dart's _onFinancialProfileUpdated by patching local state
// immediately after a successful write.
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

class FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<UserEntity>.broadcast();
  UserEntity currentUser = const UserEntity(
    id: 'uid-1',
    email: 'user@example.com',
    currency: 'PKR',
  );

  void emitUser(UserEntity u) => _controller.add(u);

  @override
  Stream<UserEntity> get user => _controller.stream;

  @override
  Future<void> updateFinancialProfile({double? monthlyIncome, String? currency}) async {
    // Simulates the real repo: writes "to Firestore" but does NOT push
    // anything onto the `user` stream — that's the whole point of the bug.
    currentUser = currentUser.copyWith(monthlyIncome: monthlyIncome, currency: currency);
  }

  @override
  Future<void> signIn({required String email, required String password}) => throw UnimplementedError();

  @override
  Future<void> signOut() => throw UnimplementedError();

  @override
  Future<UserEntity> signUp({
    required String email,
    required String password,
    required String fullName,
  }) => throw UnimplementedError();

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
  });

  tearDown(() => fakeRepo.dispose());

  blocTest<AuthBloc, AuthState>(
    'currency change is reflected in AuthBloc state immediately, without a re-login',
    build: () => AuthBloc(authRepository: fakeRepo, settingsService: mockSettings),
    seed: () => AuthState.authenticated(fakeRepo.currentUser),
    act: (bloc) => bloc.add(const AuthFinancialProfileUpdated(currency: 'USD')),
    expect: () => [
      isA<AuthState>()
          .having((s) => s.status, 'status', AuthStatus.authenticated)
          .having((s) => s.user.currency, 'user.currency', 'USD'),
    ],
  );
}
