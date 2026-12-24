// Audit H3/H11: the profile screen wrote `displayName` straight to Firestore
// while the repository read the name back as `fullName`, so a saved name
// never reappeared; the settings screen read and wrote the user document for
// itself. Both now go through AuthBloc and the repository. These tests pin
// down what the bloc sends and what it leaves in state.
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
  /// What the bloc asked the repository to write, for assertions.
  final List<Map<String, Object?>> profileWrites = [];
  final List<Map<String, Object?>> preferenceWrites = [];

  Failure? failWith;

  @override
  Future<Result<void>> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? bio,
  }) async {
    profileWrites.add({
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'bio': bio,
    });
    final failure = failWith;
    return failure != null ? Err(failure) : const Ok(null);
  }

  @override
  Future<Result<void>> updatePreferences({
    String? currency,
    bool? autoScanReceipts,
    bool? pushNotifications,
    bool? emailReports,
  }) async {
    preferenceWrites.add({
      'currency': currency,
      'autoScanReceipts': autoScanReceipts,
      'pushNotifications': pushNotifications,
      'emailReports': emailReports,
    });
    final failure = failWith;
    return failure != null ? Err(failure) : const Ok(null);
  }
}

void main() {
  late FakeAuthRepository fakeRepo;
  late MockSettingsService mockSettings;

  const seedUser = UserEntity(
    id: 'uid-1',
    email: 'user@example.com',
    fullName: 'Old Name',
  );

  setUp(() {
    fakeRepo = FakeAuthRepository();
    mockSettings = MockSettingsService();
  });

  tearDown(() => fakeRepo.dispose());

  AuthBloc build() =>
      AuthBloc(authRepository: fakeRepo, settingsService: mockSettings);

  blocTest<AuthBloc, AuthState>(
    'a profile save goes through the repository as fullName and shows in '
    'state at once, without a re-login (audit H3)',
    build: build,
    seed: () => const AuthState.authenticated(seedUser),
    act: (bloc) => bloc.add(
      const AuthProfileUpdated(
        fullName: 'New Name',
        phoneNumber: '03001234567',
        bio: 'Saving up.',
      ),
    ),
    expect: () => [
      isA<AuthState>()
          .having((s) => s.status, 'status', AuthStatus.authenticated)
          .having((s) => s.user.fullName, 'user.fullName', 'New Name')
          .having((s) => s.user.phoneNumber, 'user.phoneNumber', '03001234567')
          .having((s) => s.user.bio, 'user.bio', 'Saving up.'),
    ],
    verify: (_) {
      expect(fakeRepo.profileWrites, hasLength(1));
      expect(fakeRepo.profileWrites.single['fullName'], 'New Name');
    },
  );

  blocTest<AuthBloc, AuthState>(
    'a preference toggle is written through the repository and reflected in '
    'the user, so the settings screen never reads Firestore (audit H11)',
    build: build,
    seed: () => const AuthState.authenticated(seedUser),
    act: (bloc) =>
        bloc.add(const AuthPreferencesUpdated(autoScanReceipts: false)),
    expect: () => [
      isA<AuthState>().having(
        (s) => s.user.preferences.autoScanReceipts,
        'preferences.autoScanReceipts',
        false,
      ),
    ],
    verify: (_) {
      expect(fakeRepo.preferenceWrites, hasLength(1));
      expect(fakeRepo.preferenceWrites.single['autoScanReceipts'], false);
      expect(
        fakeRepo.preferenceWrites.single['currency'],
        isNull,
        reason: 'only the toggle that changed is sent',
      );
    },
  );

  blocTest<AuthBloc, AuthState>(
    'a failed save leaves a friendly message, never exception text (audit H2)',
    build: () {
      fakeRepo.failWith = const NetworkFailure(
        debugDetail: 'SocketException: ...',
      );
      return build();
    },
    seed: () => const AuthState.authenticated(seedUser),
    act: (bloc) => bloc.add(const AuthProfileUpdated(fullName: 'New Name')),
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
