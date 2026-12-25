import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_session.dart';

part 'chat_dto.freezed.dart';
part 'chat_dto.g.dart';

/// A chat session as the API sends it.
///
/// No messages: the session list and a session's messages are two pages,
/// because a conversation can be thousands of turns long and a list of
/// conversations must not pull any of them down (audit C1). The entity's
/// `messages` is filled by the screen from `getMessagePage`.
@freezed
abstract class ChatSessionDto with _$ChatSessionDto {
  const factory ChatSessionDto({
    required String id,
    @Default('New Chat') String title,

    /// UTC. The sort key behind "newest", after pinned.
    required DateTime updatedAt,
    @Default(false) bool isPinned,
  }) = _ChatSessionDto;

  const ChatSessionDto._();

  factory ChatSessionDto.fromJson(Map<String, dynamic> json) =>
      _$ChatSessionDtoFromJson(json);

  ChatSession toEntity() => ChatSession(
    id: id,
    title: title,
    messages: const [],
    updatedAt: updatedAt.toUtc(),
    isPinned: isPinned,
  );
}

/// One turn of a conversation.
@freezed
abstract class ChatMessageDto with _$ChatMessageDto {
  const factory ChatMessageDto({
    required String text,
    @JsonKey(fromJson: _roleFromJson, toJson: _roleToJson)
    required MessageRole role,

    /// UTC.
    required DateTime timestamp,
  }) = _ChatMessageDto;

  const ChatMessageDto._();

  factory ChatMessageDto.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageDtoFromJson(json);

  ChatMessage toEntity() => ChatMessage(
    text: text,
    role: role,
    timestamp: timestamp.toUtc(),
  );

  factory ChatMessageDto.fromEntity(ChatMessage entity) => ChatMessageDto(
    text: entity.text,
    role: entity.role,
    timestamp: entity.timestamp.toUtc(),
  );
}

/// One answer from `POST /ai/chat`.
///
/// Not a freezed model: the proposal's arguments are a model's claim about
/// what the user wants, and generated parsing would turn them into typed
/// fields as though they had been checked. They are kept as the raw map they
/// arrived as, and the repository runs them through `AiActionValidator`,
/// which is where the claim is tested (audit C2).
class ChatAnswerDto {
  const ChatAnswerDto({required this.text, this.toolName, this.args});

  final String text;

  /// The tool the assistant called, if it called one.
  final String? toolName;

  /// Its arguments, unexamined.
  final Map<String, dynamic>? args;

  bool get hasProposal => toolName != null;

  static ChatAnswerDto read(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'chat answer was ${data.runtimeType}, not an object',
      );
    }

    final text = data['text'];
    final proposal = data['proposal'];

    if (proposal == null) {
      // No proposal, so the text is the whole answer and an empty one would
      // leave a blank bubble in the transcript.
      if (text is! String || text.isEmpty) {
        throw ServerFailure(debugDetail: 'chat answer had no text');
      }
      return ChatAnswerDto(text: text);
    }

    if (proposal is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'chat proposal was ${proposal.runtimeType}',
      );
    }

    final tool = proposal['tool'];
    if (tool is! String || tool.isEmpty) {
      throw ServerFailure(debugDetail: 'chat proposal named no tool');
    }

    return ChatAnswerDto(
      text: text is String ? text : '',
      toolName: tool,
      // Everything but `tool` is an argument. Copied rather than passed
      // through, so the validator cannot be handed a map the parser still
      // holds a reference to.
      args: {
        for (final entry in proposal.entries)
          if (entry.key != 'tool') entry.key: entry.value,
      },
    );
  }
}

/// `user` / `model` (BACKEND_CONTRACT.md §1.6).
String _roleToJson(MessageRole role) => role.name;

/// Strict. A model turn shown as the user's own would put words in their
/// mouth in their own transcript, and the next request would send it back as
/// something they said.
MessageRole _roleFromJson(Object? raw) {
  for (final value in MessageRole.values) {
    if (value.name == raw) return value;
  }
  throw ServerFailure(debugDetail: 'unknown message role: $raw');
}
