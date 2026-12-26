import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The "Don't have an account? Sign Up" line at the foot of every auth screen.
///
/// It was written out three times, as a `Row` holding a `Text` and a bare
/// `GestureDetector`. That shape has two faults the three copies shared: at a
/// large system font the sentence is wider than a small phone and the row
/// overflows, and a `GestureDetector` around a line of text is a tap target
/// about 20 logical pixels tall, well under the 48 CLAUDE.md §11 asks for.
///
/// A [Wrap] lets the link drop to its own line instead of overflowing, and a
/// [TextButton] gives it a real target and a spoken role.
class AuthPrompt extends StatelessWidget {
  const AuthPrompt({
    required this.question,
    required this.actionLabel,
    required this.onAction,
    super.key,
  });

  /// The part that is not a link, such as "Don't have an account?".
  final String question;

  /// The link's text, such as "Sign Up".
  final String actionLabel;

  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          question,
          style: textTheme.bodyMedium?.copyWith(
            color: AppColors.textOnDarkMuted,
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          child: Text(
            actionLabel,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.neon,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
