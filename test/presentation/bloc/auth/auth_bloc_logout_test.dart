// Audit reference: SECURITY_AUDIT.md — Section 3 (Logout).
//
// Verifies that AuthBloc actually transitions to `unauthenticated` when
// AuthLogoutRequested is fired (the state the root MaterialApp/BlocBuilder in
// main.dart relies on to swap the authenticated app shell out for the login
// screen). This is a regression guard for the logout flow itself — it does
// NOT cover the navigator-stack-clearing gap documented in the audit (see
// the widget test in
// test/presentation/pages/settings/logout_navigation_test.dart for that).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';

import '../../../fakes/fake_auth_repository.dart';

class MockSettingsService extends Mock implements SettingsService {}

/// Minimal hand-written fake so the test controls exactly when the user
/// stream emits, without going anywhere near a real backend.
class FakeAuthRepository extends FakeAuthRepositoryBase {
  @override
  Future<Result<void>> signIn({
    required String email,
    required String password,
  }) async {
    emitUser(const UserEntity(id: 'uid-1', email: 'user@example.com'));
    return const Ok(null);
  }

  @override
  Future<Result<void>> signOut() async {
    emitUser(UserEntity.empty);
    return const Ok(null);
  }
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
    build: () =>
        AuthBloc(authRepository: fakeRepo, settingsService: mockSettings),
    act: (bloc) async {
      bloc.add(const AuthLoginRequested('user@example.com', 'Password1!'));
      await Future.delayed(const Duration(milliseconds: 20));
      bloc.add(AuthLogoutRequested());
    },
    expect: () => [
      const AuthState.loading(),
      isA<AuthState>().having(
        (s) => s.status,
        'status',
        AuthStatus.authenticated,
      ),
      isA<AuthState>().having(
        (s) => s.status,
        'status',
        AuthStatus.unauthenticated,
      ),
    ],
  );
}
