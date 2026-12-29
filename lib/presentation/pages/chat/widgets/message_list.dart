import 'package:flutter/material.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/chat_message.dart';
import 'chat_bubble.dart';
import 'load_older_button.dart';
import 'thinking_bubble.dart';

/// The open conversation.
///
/// Built in reverse, which is what a chat is: the newest turn sits at the
/// bottom and the list starts there, so nothing has to be scrolled into
/// place after a frame. What this replaced scheduled a scroll-to-bottom
/// from inside the builder on *every* rebuild, so tapping "Load earlier
/// messages" dragged the user straight back down to the newest one and the
/// page they had asked for scrolled past unread.
class MessageList extends StatefulWidget {
  const MessageList({
    super.key,
    required this.messages,
    required this.isThinking,
    required this.hasOlder,
    required this.isLoadingOlder,
    required this.onLoadOlder,
  });

  final List<ChatMessage> messages;

  /// A question has been sent and the reply has not come back yet.
  final bool isThinking;

  final bool hasOlder;
  final bool isLoadingOlder;
  final VoidCallback onLoadOlder;

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  final ScrollController _controller = ScrollController();

  /// The newest turn this list has already shown.
  ///
  /// Set from whatever is on screen at the first build, so opening an old
  /// conversation shows it as it was written rather than replaying it.
  late DateTime? _newestAt = widget.messages.isEmpty
      ? null
      : widget.messages.last.timestamp;

  /// The one reply that is typing itself out, if any.
  DateTime? _typing;

  @override
  void didUpdateWidget(MessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.messages.isEmpty) {
      _newestAt = null;
      _typing = null;
      return;
    }

    final newest = widget.messages.last;
    // Older messages arriving at the top leave the newest one alone, which
    // is how this tells a page of history from a new turn.
    if (_newestAt != null && !newest.timestamp.isAfter(_newestAt!)) return;
    _newestAt = newest.timestamp;

    // Assigned, not setState: didUpdateWidget is followed by this widget's
    // own build, so marking it dirty again would only do the work twice.
    if (newest.role == MessageRole.model) {
      _typing = newest.timestamp;
    } else {
      // A reply that lands while the user is reading further up leaves the
      // view where it is. Their own message does not: sending is a
      // deliberate act and its result belongs on screen.
      _scrollToLatest();
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      // Reversed, so the newest turn is offset zero. No measuring, and no
      // guessing at the extent of items that have not been built.
      _controller.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thinking = widget.isThinking ? 1 : 0;

    return ListView.builder(
      controller: _controller,
      reverse: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: thinking + widget.messages.length + (widget.hasOlder ? 1 : 0),
      itemBuilder: (context, index) {
        if (thinking == 1 && index == 0) return const ThinkingBubble();

        final messageIndex = widget.messages.length - 1 - (index - thinking);
        if (messageIndex < 0) {
          // Past the oldest message on screen: the far end of a reversed
          // list is the top of the conversation (audit C1).
          return LoadOlderButton(
            isLoading: widget.isLoadingOlder,
            onPressed: widget.onLoadOlder,
          );
        }

        final message = widget.messages[messageIndex];
        return ChatBubble(
          // Identity, not position: a page prepended above shifts every
          // index, and without a key Flutter would rebuild each bubble with
          // its neighbour's text (CLAUDE.md §8).
          key: ValueKey(
            '${message.timestamp.microsecondsSinceEpoch}-${message.role.name}',
          ),
          message: message,
          typeItOut: _typing == message.timestamp,
        );
      },
    );
  }
}
