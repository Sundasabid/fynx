import 'package:flutter/material.dart';

/// The text box a forwarded message is pasted into.
class SmsPasteView extends StatelessWidget {
  const SmsPasteView({
    required this.controller,
    required this.isWorking,
    required this.onParse,
    this.errorMessage,
    super.key,
  });

  final TextEditingController controller;
  final bool isWorking;

  /// Null while a read is in flight, which is what stops a second tap paying
  /// for a second model call.
  final VoidCallback? onParse;

  /// Already friendly: `Failure.userMessage`, or the parser's "this is not a
  /// transaction" answer. Never exception text (audit H2).
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = errorMessage;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Paste your bank or wallet SMS here, and Fynx will read it.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: controller,
          maxLines: 6,
          // The whole message is the input, so it is capitalised and
          // punctuated as the bank sent it.
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            hintText: 'e.g. "HBL: Rs. 2,500 debited from account…"',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              message,
              // Spoken as soon as it appears, rather than only found by
              // someone who happens to swipe over it (CLAUDE.md §11).
              semanticsLabel: message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: onParse,
            child: isWorking
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: 'Reading the message',
                    ),
                  )
                : const Text('Parse Message'),
          ),
        ),
      ],
    );
  }
}
