import 'package:equatable/equatable.dart';
import '../../../domain/entities/ai_action.dart';
import '../../../domain/entities/transaction.dart';

abstract class ChatEvent extends Equatable {
  const ChatEvent();

  @override
  List<Object?> get props => [];
}

class SendMessageRequested extends ChatEvent {
  final String message;
  final List<TransactionEntity> transactions;

  /// The user's own category names. Any category the assistant proposes is
  /// matched against this list and rejected if it is not in it (audit C2).
  final List<String> allowedCategories;

  /// Shows the user what the assistant wants to change and waits for an
  /// answer. Supplied by the page, because only the page can show a dialog.
  /// Omitted (as in tests), every data-changing tool call is refused.
  final AiActionConfirmer? confirmAction;

  const SendMessageRequested({
    required this.message,
    required this.transactions,
    this.allowedCategories = const [],
    this.confirmAction,
  });

  // confirmAction is intentionally outside props: it is a closure created
  // fresh on every build, so including it would make two otherwise identical
  // events compare unequal.
  @override
  List<Object?> get props => [message, transactions, allowedCategories];
}

class LoadSessionsRequested extends ChatEvent {}

/// Appends the next page of sessions to the drawer list (audit C1).
class LoadMoreSessionsRequested extends ChatEvent {}

/// Prepends the page of messages before the oldest one on screen.
class LoadOlderMessagesRequested extends ChatEvent {}

class SelectSessionRequested extends ChatEvent {
  final String sessionId;
  const SelectSessionRequested(this.sessionId);

  @override
  List<Object?> get props => [sessionId];
}

class CreateNewSessionRequested extends ChatEvent {
  final String? title;
  const CreateNewSessionRequested({this.title});

  @override
  List<Object?> get props => [title];
}

class DeleteSessionRequested extends ChatEvent {
  final String sessionId;
  const DeleteSessionRequested(this.sessionId);

  @override
  List<Object?> get props => [sessionId];
}

class DeselectSessionRequested extends ChatEvent {}

class UpdateSessionTitleRequested extends ChatEvent {
  final String sessionId;
  final String title;

  const UpdateSessionTitleRequested({
    required this.sessionId,
    required this.title,
  });

  @override
  List<Object?> get props => [sessionId, title];
}

class TogglePinSessionRequested extends ChatEvent {
  final String sessionId;
  final bool isPinned;

  const TogglePinSessionRequested({
    required this.sessionId,
    required this.isPinned,
  });

  @override
  List<Object?> get props => [sessionId, isPinned];
}

class ClearChatRequested extends ChatEvent {}
