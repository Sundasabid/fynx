import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// Four openers, offered only while a conversation is still empty.
///
/// A scrolling Row rather than a horizontal ListView in a box 50 logical
/// pixels tall: four fixed chips need no laziness, and the box could only
/// overflow once the system font grew (audit M13).
class ChatQuickActions extends StatelessWidget {
  const ChatQuickActions({super.key, required this.onSelected});

  /// Called with the question itself, which goes straight to the assistant.
  final ValueChanged<String> onSelected;

  static const List<_Opener> _openers = [
    _Opener(Icons.analytics_rounded, 'Analyze my spending'),
    _Opener(Icons.account_balance_wallet_rounded, "What's my balance?"),
    _Opener(Icons.trending_up_rounded, 'How can I save more?'),
    _Opener(Icons.receipt_long_rounded, 'Show recent expenses'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            for (final opener in _openers)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ActionChip(
                  avatar: Icon(opener.icon, size: 16, color: AppColors.neon),
                  label: Text(
                    opener.question,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onPressed: () => onSelected(opener.question),
                  backgroundColor: theme.cardTheme.color,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    side: BorderSide(
                      color: AppColors.neon.withValues(alpha: 0.2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Opener {
  const _Opener(this.icon, this.question);

  final IconData icon;
  final String question;
}
