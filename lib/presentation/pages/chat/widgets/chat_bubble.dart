import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/chat_message.dart';

/// One turn of the conversation.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message, this.typeItOut = false});

  final ChatMessage message;

  /// Reveals an assistant reply a few characters at a time.
  ///
  /// Only ever true for a reply that arrived while the conversation was
  /// open. Reopening an old chat shows it whole: the list used to decide
  /// this by position, so the last answer typed itself out again every time
  /// the conversation was read back.
  final bool typeItOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.role == MessageRole.user;
    final textStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: isUser ? Colors.white : null,
    );

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        constraints: BoxConstraints(
          // sizeOf, not size: this rebuilds on a resize, not on every
          // keyboard or padding change MediaQuery publishes.
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: isUser
              ? AppColors.neon
              : (theme.cardTheme.color ?? theme.colorScheme.surface),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppRadius.lg),
            topRight: const Radius.circular(AppRadius.lg),
            bottomLeft: Radius.circular(isUser ? AppRadius.lg : 0),
            bottomRight: Radius.circular(isUser ? 0 : AppRadius.lg),
          ),
          border: isUser
              ? null
              : Border.all(color: AppColors.neon.withValues(alpha: 0.1)),
          boxShadow: [
            if (isUser)
              BoxShadow(
                color: AppColors.neon.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        // Markdown rendering is only ever applied to the AI's own replies.
        // A user's own typed message is shown as plain text — rendering it
        // through MarkdownBody would let a self-typed `![x](http://...)`
        // trigger an unsolicited network fetch (a tracking-pixel-style IP
        // leak) every time this chat re-renders.
        child: isUser
            ? Text(message.text, style: textStyle)
            : typeItOut
            ? TypewriterText(text: message.text, style: textStyle)
            : AssistantMarkdown(text: message.text, style: textStyle),
      ),
    );
  }
}

/// An assistant reply, rendered as Markdown in the app's own type.
class AssistantMarkdown extends StatelessWidget {
  const AssistantMarkdown({super.key, required this.text, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return MarkdownBody(
      data: text,
      styleSheet: MarkdownStyleSheet(
        p: style,
        strong: const TextStyle(fontWeight: FontWeight.w900),
        listBullet: const TextStyle(color: AppColors.neon),
      ),
    );
  }
}

/// Reveals [text] as if it were being typed, then hands over to Markdown.
///
/// The reveal is driven by one AnimationController, disposed with the
/// widget. What it replaced was a `while` loop calling setState once per
/// character with a 15ms delay: a 1,200-character answer meant 1,200 full
/// rebuilds of a Markdown subtree, each one re-parsing the text, over
/// eighteen seconds that nobody waits through (CLAUDE.md §1). The loop also
/// had no way to stop other than the widget going away, so a reply that was
/// replaced mid-type kept typing the old one.
///
/// Plain text while it types and Markdown once it lands, so the parse
/// happens once rather than on every frame. Half-typed Markdown reads as
/// its own source anyway — `**bo` is not bold yet whichever way it is
/// rendered — so there is nothing to gain by parsing it sixty times a
/// second.
class TypewriterText extends StatefulWidget {
  const TypewriterText({super.key, required this.text, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<TypewriterText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _typingTime(widget.text),
  )..forward();

  /// 15ms a character, but never more than a second and a half in total: a
  /// long answer speeds up instead of making the user wait for it.
  static Duration _typingTime(String text) =>
      Duration(milliseconds: math.min(text.length * 15, 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Someone who has asked the system for less motion gets the answer
    // whole, and so does a screen reader: an announcement that grows by a
    // character at a time is unreadable.
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(TypewriterText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _controller
        ..duration = _typingTime(widget.text)
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.isCompleted) {
          return AssistantMarkdown(text: widget.text, style: widget.style);
        }
        final shown = (widget.text.length * _controller.value).round();
        return Text(
          '${widget.text.substring(0, shown)} ▮',
          style: widget.style,
        );
      },
    );
  }
}
