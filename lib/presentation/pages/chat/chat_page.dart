// lib/presentation/pages/chat/chat_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/ai_action.dart';
import '../../bloc/chat/chat_bloc.dart';
import '../../bloc/chat/chat_event.dart';
import '../../bloc/chat/chat_state.dart';
import 'widgets/ai_action_confirm_sheet.dart';
import 'widgets/chat_input_bar.dart';
import 'widgets/chat_quick_actions.dart';
import 'widgets/message_list.dart';
import 'widgets/session_dialogs.dart';
import 'widgets/session_list.dart';

/// The assistant: a list of past conversations, and one of them open.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  @override
  void initState() {
    super.initState();
    context.read<ChatBloc>().add(LoadSessionsRequested());
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ChatBloc, ChatState>(
      // A failure that is new, raised once.
      //
      // The failure stays in state until the next good read, so listening
      // to the state as a whole raised the same toast again on every
      // unrelated change after it — a pin, a rename, a reply.
      //
      // And only where the screen has something on it to put a toast over:
      // a session list that failed to load shows the failure as the screen
      // itself, and a toast there would say the same thing twice.
      listenWhen: (previous, current) =>
          current.failure != null &&
          current.failure != previous.failure &&
          (current.currentSessionId != null || current.sessions.isNotEmpty),
      listener: (context, state) =>
          AppToast.error(context, state.errorMessage!),
      child: BlocBuilder<ChatBloc, ChatState>(
        builder: (context, state) {
          final inConversation = state.currentSessionId != null;

          return PopScope(
            // Back out of an open conversation first, and only then off the
            // screen. PopScope replaces the deprecated WillPopScope so the
            // Android predictive-back gesture works here (audit M10).
            canPop: !inConversation,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              context.read<ChatBloc>().add(DeselectSessionRequested());
            },
            child: Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                title: Text(
                  _title(state),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                leading: PennyBackButton(
                  onPressed: () {
                    if (inConversation) {
                      context.read<ChatBloc>().add(DeselectSessionRequested());
                    } else {
                      Navigator.pop(context);
                    }
                  },
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.add_comment_rounded),
                    tooltip: 'New chat',
                    // Held while one is being created, so an impatient
                    // second tap cannot open two (CLAUDE.md §9).
                    onPressed: state.isLoading
                        ? null
                        : () => context.read<ChatBloc>().add(
                            const CreateNewSessionRequested(),
                          ),
                  ),
                ],
              ),
              body: inConversation
                  ? _Conversation(state: state)
                  : _Sessions(state: state),
            ),
          );
        },
      ),
    );
  }

  /// The open conversation's own name, or the screen's.
  String _title(ChatState state) {
    if (state.currentSessionId == null) return 'Fynx AI Advisor';
    for (final session in state.sessions) {
      if (session.id == state.currentSessionId) return session.title;
    }
    return 'Chat';
  }
}

/// Past conversations, and what can be done to one.
class _Sessions extends StatelessWidget {
  const _Sessions({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ChatBloc>();

    return SessionList(
      sessions: state.sessions,
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
      hasMore: state.hasMoreSessions,
      onRetry: () => bloc.add(LoadSessionsRequested()),
      onLoadMore: () => bloc.add(LoadMoreSessionsRequested()),
      onNewChat: () => bloc.add(const CreateNewSessionRequested()),
      onOpen: (session) => bloc.add(SelectSessionRequested(session.id)),
      onTogglePin: (session) => bloc.add(
        TogglePinSessionRequested(
          sessionId: session.id,
          isPinned: !session.isPinned,
        ),
      ),
      onRename: (session) => _rename(context, session.id, session.title),
      onDelete: (session) => _delete(context, session.id, session.title),
    );
  }

  Future<void> _rename(
    BuildContext context,
    String sessionId,
    String currentTitle,
  ) async {
    final title = await showRenameSessionDialog(
      context,
      currentTitle: currentTitle,
    );
    // The dialog is a route of its own, so this screen can be gone by the
    // time it answers (CLAUDE.md §9).
    if (title == null || !context.mounted) return;
    context.read<ChatBloc>().add(
      UpdateSessionTitleRequested(sessionId: sessionId, title: title),
    );
  }

  Future<void> _delete(
    BuildContext context,
    String sessionId,
    String title,
  ) async {
    final confirmed = await showDeleteSessionDialog(context, title: title);
    if (!confirmed || !context.mounted) return;
    context.read<ChatBloc>().add(DeleteSessionRequested(sessionId));
  }
}

/// The conversation that is open.
class _Conversation extends StatelessWidget {
  const _Conversation({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ChatBloc>();
    // The user's own message is added to the list before the request goes
    // out, so an empty list with work in flight is a conversation being
    // read back, and a full one is a reply on its way.
    final isOpening = state.messages.isEmpty && state.isLoading;
    final isBlank = state.messages.isEmpty && !state.isLoading;

    return Column(
      children: [
        Expanded(
          child: isOpening
              ? const AppLoadingView(label: 'Opening this conversation')
              : isBlank
              ? const AppEmptyView(
                  icon: Icons.auto_awesome_rounded,
                  title: "Hello! I'm Fynx AI.",
                  message:
                      'Ask me anything about your spending, budgets, or how '
                      'to save more effectively.',
                )
              : MessageList(
                  // A fresh list per conversation: its state remembers
                  // which reply has already been read out, and that does
                  // not carry from one chat to the next.
                  key: ValueKey(state.currentSessionId),
                  messages: state.messages,
                  isThinking: state.isLoading,
                  hasOlder: state.hasOlderMessages,
                  isLoadingOlder: state.isLoadingMore,
                  onLoadOlder: () => bloc.add(LoadOlderMessagesRequested()),
                ),
        ),
        if (isBlank)
          ChatQuickActions(onSelected: (question) => _send(context, question)),
        ChatInputBar(
          isBusy: state.isLoading,
          onSend: (question) => _send(context, question),
        ),
      ],
    );
  }

  void _send(BuildContext context, String question) {
    // Neither the transactions nor the categories are sent. The server
    // builds the assistant's context from the database and checks a proposed
    // category and transaction id against the user's real rows (audit H12,
    // C2), so this screen had nothing to add but a copy that could be stale.
    context.read<ChatBloc>().add(
      SendMessageRequested(
        message: question,
        confirmAction: (action) => _confirm(context, action),
      ),
    );
  }

  /// Puts an AI-requested change to the user before it runs. Returns false if
  /// this page has gone away in the meantime — an unattended prompt must
  /// never be treated as approval.
  Future<bool> _confirm(BuildContext context, AiAction action) async {
    if (!context.mounted) return false;
    return showAiActionConfirmSheet(context, action);
  }
}
