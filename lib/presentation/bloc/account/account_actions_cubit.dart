import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/repositories/auth_repository.dart';
import 'account_actions_state.dart';

/// The one-off things a signed-in user can do to their own account.
///
/// It exists because Settings and Edit Profile were doing these three
/// straight from a dialog's onPressed — `context.read<AuthRepository>()`
/// inside a widget, which is both never-ignore rule 3 (no API calls in
/// widgets) and rule 4 (go through the state layer). The result was that
/// nothing could show a spinner, a second tap sent a second request, and
/// neither action was testable without a widget.
class AccountActionsCubit extends Cubit<AccountActionsState> {
  AccountActionsCubit({required this._authRepository})
    : super(const AccountActionsState());

  final AuthRepository _authRepository;

  /// Emails a reset link. The address comes from the signed-in user, not
  /// from a field, so there is nothing here to validate.
  Future<void> sendPasswordReset(String email) => _run(
    AccountAction.passwordReset,
    () => _authRepository.sendPasswordResetEmail(email),
  );

  /// Starts a change of address. The server emails the new one and only
  /// moves the account once that link is followed.
  Future<void> changeEmail({
    required String newEmail,
    required String password,
  }) => _run(
    AccountAction.emailChange,
    () => _authRepository.updateEmail(newEmail: newEmail, password: password),
  );

  /// Signs out every device, this one included.
  Future<void> revokeAllSessions() =>
      _run(AccountAction.revokeSessions, _authRepository.revokeAllSessions);

  Future<void> _run(
    AccountAction action,
    Future<Result<void>> Function() call,
  ) async {
    // One at a time. A second tap while a request is in flight is ignored
    // rather than sending a second reset email (CLAUDE.md §9).
    if (state.isWorking) return;
    emit(
      AccountActionsState(status: AccountActionStatus.working, action: action),
    );

    final result = await call();
    // Revoking sessions signs this device out, so the screen that asked can
    // be gone before the answer lands.
    if (isClosed) return;

    switch (result) {
      case Ok():
        emit(
          AccountActionsState(status: AccountActionStatus.done, action: action),
        );
      case Err(:final failure):
        emit(
          AccountActionsState(
            status: AccountActionStatus.failed,
            action: action,
            failure: failure,
          ),
        );
    }
  }
}
