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
  });

  factory ChatState.initial() =>
      const ChatState(messages: [], sessions: [], isLoading: false);

  final List<ChatMessage> messages;
  final List<ChatSession> sessions;
  final String? currentSessionId;
  final bool isLoading;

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
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      sessions: sessions ?? this.sessions,
      currentSessionId: currentSessionId == _undefined
          ? this.currentSessionId
          : (currentSessionId as String?),
      isLoading: isLoading ?? this.isLoading,
      failure: failure == _undefined ? this.failure : (failure as Failure?),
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
  ];
}
