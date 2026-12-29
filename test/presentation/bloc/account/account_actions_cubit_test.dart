// The three account actions Settings and Edit Profile used to perform from
// inside a dialog's onPressed (never-ignore rules 3 and 4).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/domain/repositories/auth_repository.dart';
import 'package:penny/presentation/bloc/account/account_actions_cubit.dart';
import 'package:penny/presentation/bloc/account/account_actions_state.dart';

class _AuthRepository extends Mock implements AuthRepository {}

void main() {
  late _AuthRepository repository;

  setUp(() => repository = _AuthRepository());

  AccountActionsCubit build() =>
      AccountActionsCubit(authRepository: repository);

  group('a password reset', () {
    blocTest<AccountActionsCubit, AccountActionsState>(
      'reports working, then done, and names the action',
      setUp: () => when(
        () => repository.sendPasswordResetEmail(any()),
      ).thenAnswer((_) async => const Ok(null)),
      build: build,
      act: (cubit) => cubit.sendPasswordReset('someone@example.com'),
      expect: () => const [
        AccountActionsState(
          status: AccountActionStatus.working,
          action: AccountAction.passwordReset,
        ),
        AccountActionsState(
          status: AccountActionStatus.done,
          action: AccountAction.passwordReset,
        ),
      ],
      verify: (_) => verify(
        () => repository.sendPasswordResetEmail('someone@example.com'),
      ).called(1),
    );

    blocTest<AccountActionsCubit, AccountActionsState>(
      'carries the failure, and only its friendly half reaches a screen',
      setUp: () =>
          when(() => repository.sendPasswordResetEmail(any())).thenAnswer(
            (_) async => const Err(
              NetworkFailure(
                debugDetail: 'SocketException: host lookup failed',
              ),
            ),
          ),
      build: build,
      act: (cubit) => cubit.sendPasswordReset('someone@example.com'),
      skip: 1,
      expect: () => const [
        AccountActionsState(
          status: AccountActionStatus.failed,
          action: AccountAction.passwordReset,
          failure: NetworkFailure(
            debugDetail: 'SocketException: host lookup failed',
          ),
        ),
      ],
      verify: (cubit) {
        expect(
          cubit.state.errorMessage,
          'No internet connection. Please try again.',
        );
        expect(cubit.state.errorMessage, isNot(contains('SocketException')));
      },
    );

    blocTest<AccountActionsCubit, AccountActionsState>(
      'a second tap while one is in flight sends nothing',
      setUp: () => when(() => repository.sendPasswordResetEmail(any()))
          .thenAnswer((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return const Ok(null);
          }),
      build: build,
      act: (cubit) async {
        // Not awaited: both taps land while the first request is open, which
        // is what an impatient user does (CLAUDE.md §9).
        final first = cubit.sendPasswordReset('someone@example.com');
        await cubit.sendPasswordReset('someone@example.com');
        await first;
      },
      verify: (_) =>
          verify(() => repository.sendPasswordResetEmail(any())).called(1),
    );
  });

  group('a change of email', () {
    blocTest<AccountActionsCubit, AccountActionsState>(
      'passes the address and the password through unchanged',
      setUp: () => when(
        () => repository.updateEmail(
          newEmail: any(named: 'newEmail'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Ok(null)),
      build: build,
      act: (cubit) =>
          cubit.changeEmail(newEmail: 'new@example.com', password: 'hunter2'),
      expect: () => const [
        AccountActionsState(
          status: AccountActionStatus.working,
          action: AccountAction.emailChange,
        ),
        AccountActionsState(
          status: AccountActionStatus.done,
          action: AccountAction.emailChange,
        ),
      ],
      verify: (_) => verify(
        () => repository.updateEmail(
          newEmail: 'new@example.com',
          password: 'hunter2',
        ),
      ).called(1),
    );

    blocTest<AccountActionsCubit, AccountActionsState>(
      'a wrong password comes back as the message the server gave',
      setUp: () =>
          when(
            () => repository.updateEmail(
              newEmail: any(named: 'newEmail'),
              password: any(named: 'password'),
            ),
          ).thenAnswer(
            (_) async => const Err(
              UnauthorizedFailure(message: 'That password is not right.'),
            ),
          ),
      build: build,
      act: (cubit) =>
          cubit.changeEmail(newEmail: 'new@example.com', password: 'wrong'),
      skip: 1,
      verify: (cubit) {
        expect(cubit.state.status, AccountActionStatus.failed);
        expect(cubit.state.errorMessage, 'That password is not right.');
      },
    );
  });

  group('signing out everywhere', () {
    blocTest<AccountActionsCubit, AccountActionsState>(
      'reports done, which is what sends the screen to the login page',
      setUp: () => when(
        () => repository.revokeAllSessions(),
      ).thenAnswer((_) async => const Ok(null)),
      build: build,
      act: (cubit) => cubit.revokeAllSessions(),
      expect: () => const [
        AccountActionsState(
          status: AccountActionStatus.working,
          action: AccountAction.revokeSessions,
        ),
        AccountActionsState(
          status: AccountActionStatus.done,
          action: AccountAction.revokeSessions,
        ),
      ],
    );

    test('an answer that lands after the screen has gone is dropped', () async {
      // Revoking signs this device out too, so the page that asked can be
      // closed before the request comes back. Emitting then would throw.
      when(() => repository.revokeAllSessions()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return const Ok(null);
      });

      final cubit = build();
      final pending = cubit.revokeAllSessions();
      await cubit.close();
      await pending;

      expect(cubit.state.status, AccountActionStatus.working);
    });
  });

  group('which action a state is about', () {
    test('isWorkingOn tells one in flight from another', () {
      const state = AccountActionsState(
        status: AccountActionStatus.working,
        action: AccountAction.emailChange,
      );

      expect(state.isWorkingOn(AccountAction.emailChange), isTrue);
      expect(state.isWorkingOn(AccountAction.passwordReset), isFalse);
    });

    test('nothing is in flight to begin with', () {
      const state = AccountActionsState();

      expect(state.isWorking, isFalse);
      expect(state.action, isNull);
      expect(state.errorMessage, isNull);
    });
  });
}
