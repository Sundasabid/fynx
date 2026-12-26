// Regression test: changing currency from Profile wasn't reflected anywhere
// else in the app. The repository's `user` stream did not re-emit on that
// write, so every screen reading AuthBloc.state.user.currency kept showing
// the stale value. Fixed in auth_bloc.dart's _onFinancialProfileUpdated by
// patching local state immediately after a successful write — still done,
// now as an optimistic update the stream confirms a moment later.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';

import '../../../fakes/fake_auth_repository.dart';

class MockSettingsService extends Mock implements SettingsService {}

class FakeAuthRepository extends FakeAuthRepositoryBase {
  UserEntity currentUser = const UserEntity(
    id: 'uid-1',
    email: 'user@example.com',
    currency: 'PKR',
  );

  /// Set to make the next write fail, so the bloc's error path can be checked.
  Failure? failWith;

  @override
  Future<Result<void>> updateFinancialProfile({
    int? monthlyIncomeMinor,
    String? currency,
  }) async {
    final failure = failWith;
    if (failure != null) return Err(failure);

    // Simulates the real repo: writes "to Firestore" but does NOT push
    // anything onto the `user` stream — that's the whole point of the bug.
    currentUser = currentUser.copyWith(
      monthlyIncomeMinor: monthlyIncomeMinor,
      currency: currency,
    );
    return const Ok(null);
  }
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
    build: () =>
        AuthBloc(authRepository: fakeRepo, settingsService: mockSettings),
    seed: () => AuthState.authenticated(fakeRepo.currentUser),
    act: (bloc) => bloc.add(const AuthFinancialProfileUpdated(currency: 'USD')),
    expect: () => [
      isA<AuthState>()
          .having((s) => s.status, 'status', AuthStatus.authenticated)
          .having((s) => s.user.currency, 'user.currency', 'USD'),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'a failed currency change surfaces a typed failure and a friendly '
    'message, never exception text (audit H2)',
    build: () {
      fakeRepo.failWith = const NetworkFailure(
        debugDetail: 'SocketException: ...',
      );
      return AuthBloc(authRepository: fakeRepo, settingsService: mockSettings);
    },
    seed: () => AuthState.authenticated(fakeRepo.currentUser),
    act: (bloc) => bloc.add(const AuthFinancialProfileUpdated(currency: 'USD')),
    expect: () => [
      isA<AuthState>()
          .having((s) => s.failure, 'failure', isA<NetworkFailure>())
          .having(
            (s) => s.errorMessage,
            'errorMessage',
            'No internet connection. Please try again.',
          ),
    ],
  );
}
