import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// The question field and the Send button.
///
/// Owns its own controller, which is what lets the page be stateless, and
/// disposes it.
class ChatInputBar extends StatefulWidget {
  const ChatInputBar({super.key, required this.onSend, this.isBusy = false});

  /// Called with the trimmed question. Never called with an empty one.
  final ValueChanged<String> onSend;

  /// A question is already in flight. Send is held until the reply lands, so
  /// a second tap cannot queue a duplicate (CLAUDE.md §9).
  final bool isBusy;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.isBusy) return;
    widget.onSend(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: theme.inputDecorationTheme.fillColor,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: TextField(
                  controller: _controller,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  textInputAction: TextInputAction.send,
                  // A question can run to a sentence or two; the field grows
                  // to four lines rather than scrolling one line of text
                  // sideways.
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Ask about your expenses...',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: AppSpacing.md,
                    ),
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // Rebuilt on its own as the field fills and empties, so a
            // keystroke does not rebuild the field it was typed into.
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (context, value, _) {
                final canSend = !widget.isBusy && value.text.trim().isNotEmpty;
                return IconButton(
                  // The target was already 48x48, but a GestureDetector has
                  // no role and no name: a screen reader announced an image
                  // (CLAUDE.md §11).
                  tooltip: 'Send',
                  onPressed: canSend ? _send : null,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.neon,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: theme.disabledColor.withValues(
                      alpha: 0.2,
                    ),
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(AppSpacing.md),
                  ),
                  icon: const Icon(Icons.send_rounded),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
