import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/utils/validators.dart';

/// Asks before a conversation is destroyed, naming the one in question.
///
/// Resolves to false when it is dismissed: an unanswered prompt is not a
/// yes.
Future<bool> showDeleteSessionDialog(
  BuildContext context, {
  required String title,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete this chat?'),
      content: Text(
        '"$title" and everything in it will be removed. This cannot be '
        'undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text(
            'Delete',
            style: TextStyle(color: AppColors.danger),
          ),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Collects a new name for a conversation, or null if the user backed out.
Future<String?> showRenameSessionDialog(
  BuildContext context, {
  required String currentTitle,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RenameSessionDialog(currentTitle: currentTitle),
  );
}

/// A dialog rather than a function so the text controller has an owner that
/// disposes it. The previous one built a TextEditingController inside the
/// call and left it to the garbage collector, which is one leaked
/// controller per rename (CLAUDE.md never-ignore rule 12).
class _RenameSessionDialog extends StatefulWidget {
  const _RenameSessionDialog({required this.currentTitle});

  final String currentTitle;

  @override
  State<_RenameSessionDialog> createState() => _RenameSessionDialogState();
}

class _RenameSessionDialogState extends State<_RenameSessionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.currentTitle,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    // An empty name used to close nothing and say nothing: the button was
    // live, the tap did nothing at all (CLAUDE.md §9).
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename chat'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Chat name'),
          validator: (value) =>
              Validators.notEmpty(value, label: 'A chat name') ??
              Validators.maxLength(value, maximum: 60, label: 'A chat name'),
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text('Rename', style: TextStyle(color: AppColors.neon)),
        ),
      ],
    );
  }
}
