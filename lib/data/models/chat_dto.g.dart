// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ChatSessionDto _$ChatSessionDtoFromJson(Map<String, dynamic> json) =>
    _ChatSessionDto(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'New Chat',
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      isPinned: json['isPinned'] as bool? ?? false,
    );

Map<String, dynamic> _$ChatSessionDtoToJson(_ChatSessionDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'updatedAt': instance.updatedAt.toIso8601String(),
      'isPinned': instance.isPinned,
    };

_ChatMessageDto _$ChatMessageDtoFromJson(Map<String, dynamic> json) =>
    _ChatMessageDto(
      text: json['text'] as String,
      role: _roleFromJson(json['role']),
      timestamp: DateTime.parse(json['timestamp'] as String),
    );

Map<String, dynamic> _$ChatMessageDtoToJson(_ChatMessageDto instance) =>
    <String, dynamic>{
      'text': instance.text,
      'role': _roleToJson(instance.role),
      'timestamp': instance.timestamp.toIso8601String(),
    };
