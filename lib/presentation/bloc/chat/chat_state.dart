import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/chat_session.dart';

class ChatState extends Equatable {
  const ChatState({
    required this.messages,
    required this.sessions,
    required this.isLoading,
    this.currentSessionId,
    this.failure,
    this.sessionsCursor,
    this.messagesCursor,
    this.isLoadingMore = false,
  });

  factory ChatState.initial() =>
      const ChatState(messages: [], sessions: [], isLoading: false);

  final List<ChatMessage> messages;
  final List<ChatSession> sessions;
  final String? currentSessionId;
  final bool isLoading;

  /// Where the next page of sessions starts, or null at the end of the list.
  /// Opaque on purpose: the UI only asks "is there more?" (audit C1).
  final String? sessionsCursor;

  /// Where the next page of *older* messages starts, or null when the whole
  /// conversation is loaded.
  final String? messagesCursor;

  /// A page after the first is in flight, so the list shows a small loader
  /// at its edge instead of replacing what is already on screen.
  final bool isLoadingMore;

  bool get hasMoreSessions => sessionsCursor != null;
  bool get hasOlderMessages => messagesCursor != null;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;

  ChatState copyWith({
    List<ChatMessage>? messages,
    List<ChatSession>? sessions,
    Object? currentSessionId = _undefined,
    bool? isLoading,
    Object? failure = _undefined,
    Object? sessionsCursor = _undefined,
    Object? messagesCursor = _undefined,
    bool? isLoadingMore,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      sessions: sessions ?? this.sessions,
      currentSessionId: currentSessionId == _undefined
          ? this.currentSessionId
          : (currentSessionId as String?),
      isLoading: isLoading ?? this.isLoading,
      failure: failure == _undefined ? this.failure : (failure as Failure?),
      sessionsCursor: sessionsCursor == _undefined
          ? this.sessionsCursor
          : (sessionsCursor as String?),
      messagesCursor: messagesCursor == _undefined
          ? this.messagesCursor
          : (messagesCursor as String?),
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }

  static const _undefined = Object();

  @override
  List<Object?> get props => [
    messages,
    sessions,
    currentSessionId,
    isLoading,
    failure,
    sessionsCursor,
    messagesCursor,
    isLoadingMore,
  ];
}
