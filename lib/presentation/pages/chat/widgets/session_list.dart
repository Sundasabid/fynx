import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/widgets/feedback/screen_state_views.dart';
import '../../../../domain/entities/chat_session.dart';
import 'session_card.dart';

/// Past conversations, and the four things this list can be: loading,
/// failed, empty, or a page of chats.
///
/// A failed read used to land on "No Recent Chats" with a toast over it:
/// the two states a user cannot tell apart, since one means there is
/// nothing and the other means we could not find out (CLAUDE.md §3).
class SessionList extends StatefulWidget {
  const SessionList({
    super.key,
    required this.sessions,
    required this.isLoading,
    required this.errorMessage,
    required this.hasMore,
    required this.onRetry,
    required this.onLoadMore,
    required this.onNewChat,
    required this.onOpen,
    required this.onRename,
    required this.onTogglePin,
    required this.onDelete,
  });

  final List<ChatSession> sessions;
  final bool isLoading;
  final String? errorMessage;
  final bool hasMore;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final VoidCallback onNewChat;
  final ValueChanged<ChatSession> onOpen;
  final ValueChanged<ChatSession> onRename;
  final ValueChanged<ChatSession> onTogglePin;
  final ValueChanged<ChatSession> onDelete;

  @override
  State<SessionList> createState() => _SessionListState();
}

class _SessionListState extends State<SessionList> {
  @override
  Widget build(BuildContext context) {
    if (widget.sessions.isEmpty) {
      if (widget.isLoading) {
        return const AppLoadingView(label: 'Loading your chats');
      }
      final error = widget.errorMessage;
      if (error != null) {
        return AppErrorView(message: error, onRetry: widget.onRetry);
      }
      return AppEmptyView(
        icon: Icons.chat_rounded,
        title: 'No chats yet',
        message: 'Ask Fynx about your spending, budgets or how to save more.',
        action: FilledButton.icon(
          onPressed: widget.onNewChat,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Start first chat'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.sm,
          ),
          child: Text(
            'Recent conversations',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: AppColors.neon,
              letterSpacing: 1.2,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.md - 2),
            itemCount: widget.sessions.length + (widget.hasMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == widget.sessions.length) {
                _askForNextPage();
                return const _PageLoader();
              }
              final session = widget.sessions[index];
              return SessionCard(
                key: ValueKey(session.id),
                session: session,
                onTap: () => widget.onOpen(session),
                onRename: () => widget.onRename(session),
                onTogglePin: () => widget.onTogglePin(session),
                onDelete: () => widget.onDelete(session),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Requested after the frame, never during it.
  ///
  /// The loader row used to add the event straight from itemBuilder, which
  /// is a side effect inside build: the bloc emits, the list rebuilds, and
  /// the framework is being asked to change state it is in the middle of
  /// reading.
  void _askForNextPage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onLoadMore();
    });
  }
}

class _PageLoader extends StatelessWidget {
  const _PageLoader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: Semantics(
            label: 'Loading more chats',
            liveRegion: true,
            child: const CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.neon,
            ),
          ),
        ),
      ),
    );
  }
}
