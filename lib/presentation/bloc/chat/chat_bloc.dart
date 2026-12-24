// lib/presentation/bloc/chat/chat_bloc.dart
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../core/pagination/paginated.dart';
import '../../../core/utils/app_logger.dart';
import '../../../domain/entities/chat_message.dart';
import '../../../domain/entities/chat_session.dart';
import '../../../domain/repositories/chat_repository.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatRepository chatRepository;

  ChatBloc({required this.chatRepository}) : super(ChatState.initial()) {
    on<SendMessageRequested>(_onSendMessage);
    on<LoadSessionsRequested>(_onLoadSessions);
    on<LoadMoreSessionsRequested>(_onLoadMoreSessions);
    on<LoadOlderMessagesRequested>(_onLoadOlderMessages);
    on<SelectSessionRequested>(_onSelectSession);
    on<CreateNewSessionRequested>(_onCreateNewSession);
    on<DeleteSessionRequested>(_onDeleteSession);
    on<DeselectSessionRequested>(_onDeselectSession);
    on<UpdateSessionTitleRequested>(_onUpdateSessionTitle);
    on<TogglePinSessionRequested>(_onTogglePinSession);
    on<ClearChatRequested>(_onClearChat);
  }

  void _onDeselectSession(
    DeselectSessionRequested event,
    Emitter<ChatState> emit,
  ) {
    emit(state.copyWith(currentSessionId: null, messages: []));
  }

  Future<void> _onLoadSessions(
    LoadSessionsRequested event,
    Emitter<ChatState> emit,
  ) async {
    switch (await chatRepository.getSessionPage(PageRequest())) {
      case Ok(:final value):
        emit(
          state.copyWith(
            sessions: value.items,
            sessionsCursor: value.nextCursor,
            failure: null,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(failure: failure));
    }
  }

  Future<void> _onLoadMoreSessions(
    LoadMoreSessionsRequested event,
    Emitter<ChatState> emit,
  ) async {
    final cursor = state.sessionsCursor;
    // Guard against a scroll callback firing twice: one page at a time, and
    // nothing at all once the last page is in (CLAUDE.md pagination rules).
    if (cursor == null || state.isLoadingMore) return;
    emit(state.copyWith(isLoadingMore: true, failure: null));

    switch (await chatRepository.getSessionPage(PageRequest(cursor: cursor))) {
      case Ok(:final value):
        emit(
          state.copyWith(
            sessions: [...state.sessions, ...value.items],
            sessionsCursor: value.nextCursor,
            isLoadingMore: false,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoadingMore: false, failure: failure));
    }
  }

  Future<void> _onLoadOlderMessages(
    LoadOlderMessagesRequested event,
    Emitter<ChatState> emit,
  ) async {
    final sessionId = state.currentSessionId;
    final cursor = state.messagesCursor;
    if (sessionId == null || cursor == null || state.isLoadingMore) return;
    emit(state.copyWith(isLoadingMore: true, failure: null));

    switch (await chatRepository.getMessagePage(
      sessionId,
      PageRequest(cursor: cursor),
    )) {
      case Ok(:final value):
        emit(
          state.copyWith(
            // Older rows go in front: the list reads oldest to newest.
            messages: [...value.items, ...state.messages],
            messagesCursor: value.nextCursor,
            isLoadingMore: false,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoadingMore: false, failure: failure));
    }
  }

  Future<void> _onSelectSession(
    SelectSessionRequested event,
    Emitter<ChatState> emit,
  ) async {
    emit(
      state.copyWith(
        isLoading: true,
        currentSessionId: event.sessionId,
        messages: [],
        failure: null,
      ),
    );

    switch (await chatRepository.getMessagePage(
      event.sessionId,
      PageRequest(),
    )) {
      case Ok(:final value):
        emit(
          state.copyWith(
            messages: value.items,
            messagesCursor: value.nextCursor,
            isLoading: false,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onCreateNewSession(
    CreateNewSessionRequested event,
    Emitter<ChatState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, failure: null));

    final title =
        event.title ??
        "New Chat ${DateTime.now().hour}:${DateTime.now().minute}";

    switch (await chatRepository.createSession(title)) {
      case Ok(:final value):
        emit(
          state.copyWith(
            sessions: List<ChatSession>.from(state.sessions)..insert(0, value),
            currentSessionId: value.id,
            messages: [],
            isLoading: false,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onDeleteSession(
    DeleteSessionRequested event,
    Emitter<ChatState> emit,
  ) async {
    if (await chatRepository.deleteSession(event.sessionId)
        case Err(:final failure)) {
      emit(state.copyWith(failure: failure));
      return;
    }

    final wasOpen = state.currentSessionId == event.sessionId;
    emit(
      state.copyWith(
        sessions: state.sessions
            .where((s) => s.id != event.sessionId)
            .toList(),
        currentSessionId: wasOpen ? null : state.currentSessionId,
        messages: wasOpen ? [] : state.messages,
        failure: null,
      ),
    );
  }

  Future<void> _onUpdateSessionTitle(
    UpdateSessionTitleRequested event,
    Emitter<ChatState> emit,
  ) async {
    if (await chatRepository.updateSessionTitle(event.sessionId, event.title)
        case Err(:final failure)) {
      emit(state.copyWith(failure: failure));
      return;
    }

    emit(
      state.copyWith(
        sessions: state.sessions
            .map(
              (s) => s.id == event.sessionId
                  ? s.copyWith(title: event.title)
                  : s,
            )
            .toList(),
        failure: null,
      ),
    );
  }

  Future<void> _onTogglePinSession(
    TogglePinSessionRequested event,
    Emitter<ChatState> emit,
  ) async {
    if (await chatRepository.updateSessionPinStatus(
          event.sessionId,
          event.isPinned,
        )
        case Err(:final failure)) {
      emit(state.copyWith(failure: failure));
      return;
    }

    // Sorted here as well as in the repository, so the row moves in the same
    // frame as the tap instead of after the next read.
    final updatedSessions =
        state.sessions
            .map(
              (s) => s.id == event.sessionId
                  ? s.copyWith(isPinned: event.isPinned)
                  : s,
            )
            .toList()
          ..sort((a, b) {
            if (a.isPinned && !b.isPinned) return -1;
            if (!a.isPinned && b.isPinned) return 1;
            return b.updatedAt.compareTo(a.updatedAt);
          });

    emit(state.copyWith(sessions: updatedSessions, failure: null));
  }

  Future<void> _onSendMessage(
    SendMessageRequested event,
    Emitter<ChatState> emit,
  ) async {
    if (event.message.trim().isEmpty) return;

    // 1. Make sure there is a session to write to.
    final String sessionId;
    final openSessionId = state.currentSessionId;

    if (openSessionId == null) {
      switch (await chatRepository.createSession(
        _generateTitle(event.message),
      )) {
        case Ok(:final value):
          sessionId = value.id;
          emit(
            state.copyWith(
              currentSessionId: value.id,
              sessions: List<ChatSession>.from(state.sessions)
                ..insert(0, value),
              failure: null,
            ),
          );
        case Err(:final failure):
          emit(state.copyWith(isLoading: false, failure: failure));
          return;
      }
    } else {
      sessionId = openSessionId;

      // Give a still-unnamed session a title from its first message. A
      // rename that fails is logged, not shown: the message itself matters
      // more than its title.
      final session = _sessionById(sessionId);
      if (session != null &&
          session.title.startsWith("New Chat") &&
          state.messages.isEmpty) {
        final newTitle = _generateTitle(event.message);

        if (await chatRepository.updateSessionTitle(sessionId, newTitle)
            case Err(:final failure)) {
          AppLogger.error('chat', 'session not renamed', failure);
        } else {
          emit(
            state.copyWith(
              sessions: state.sessions
                  .map(
                    (s) =>
                        s.id == sessionId ? s.copyWith(title: newTitle) : s,
                  )
                  .toList(),
            ),
          );
        }
      }
    }

    // 2. Show the user's own message straight away.
    final userMessage = ChatMessage(
      text: event.message,
      role: MessageRole.user,
      timestamp: DateTime.now(),
    );
    final updatedMessages = List<ChatMessage>.from(state.messages)
      ..add(userMessage);

    emit(
      state.copyWith(
        messages: updatedMessages,
        isLoading: true,
        failure: null,
      ),
    );

    if (await chatRepository.saveMessage(sessionId, userMessage)
        case Err(:final failure)) {
      AppLogger.error('chat', 'user message not saved', failure);
    }

    // 3. Ask the model. The repository turns a provider error into a
    //    Failure, so nothing here stringifies an exception (audit H2).
    switch (await chatRepository.getChatResponse(
      history: updatedMessages,
      message: event.message,
      transactions: event.transactions,
      allowedCategories: event.allowedCategories,
      confirmAction: event.confirmAction,
    )) {
      case Ok(:final value):
        if (await chatRepository.saveMessage(sessionId, value)
            case Err(:final failure)) {
          AppLogger.error('chat', 'reply not saved', failure);
        }
        emit(
          state.copyWith(
            messages: List<ChatMessage>.from(updatedMessages)..add(value),
            isLoading: false,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  ChatSession? _sessionById(String id) {
    for (final session in state.sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  String _generateTitle(String firstMessage) {
    if (firstMessage.length <= 30) {
      return firstMessage.replaceAll('\n', ' ');
    }
    return "${firstMessage.substring(0, 27).replaceAll('\n', ' ')}...";
  }

  void _onClearChat(ClearChatRequested event, Emitter<ChatState> emit) {
    emit(ChatState.initial());
  }
}
