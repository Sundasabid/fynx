import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';

/// Which one-off account action a state is about.
///
/// Carried so a screen that offers several of them knows which finished:
/// "Reset link sent" and "Signed out everywhere" are not interchangeable.
enum AccountAction { passwordReset, emailChange, revokeSessions }

enum AccountActionStatus { idle, working, done, failed }

/// The state of a single account action.
///
/// Deliberately not part of [AuthState]: that one is the session, and every
/// screen reads `state.user` off it. Running a password reset through it
/// would emit `loading` and then `passwordResetSuccess`, both of which carry
/// no user — so asking for a reset link from Settings would empty the user's
/// own name out of every screen while the request was in flight.
class AccountActionsState extends Equatable {
  const AccountActionsState({
    this.status = AccountActionStatus.idle,
    this.action,
    this.failure,
  });

  final AccountActionStatus status;

  /// The action this state is about, or null before any has been asked for.
  final AccountAction? action;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;

  bool get isWorking => status == AccountActionStatus.working;

  /// True while [which] in particular is in flight, so one dialog's button
  /// does not spin because another action is running.
  bool isWorkingOn(AccountAction which) => isWorking && action == which;

  @override
  List<Object?> get props => [status, action, failure];
}
