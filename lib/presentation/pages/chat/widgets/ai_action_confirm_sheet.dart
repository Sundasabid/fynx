// lib/presentation/pages/chat/widgets/ai_action_confirm_sheet.dart
//
// The confirmation step for an AI-requested change to the user's financial
// data (audit C2). The assistant can add and delete transactions, set
// budgets and rewrite monthly income; none of it is applied until the user
// has read exactly what will change and tapped the affirmative button.
//
// Dismissing the sheet — back button, tap outside, swipe down — counts as
// "no", because the default for an unanswered prompt must be to change
// nothing.

import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../domain/entities/ai_action.dart';

/// Shows [action] and resolves true only if the user explicitly approves.
Future<bool> showAiActionConfirmSheet(
  BuildContext context,
  AiAction action,
) async {
  final approved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).cardTheme.color,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => _AiActionConfirmSheet(action: action),
  );
  return approved ?? false;
}

class _AiActionConfirmSheet extends StatelessWidget {
  final AiAction action;

  const _AiActionConfirmSheet({required this.action});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = action.isDestructive
        ? theme.colorScheme.error
        : AppColors.neon;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Icon(
                action.isDestructive
                    ? Icons.warning_amber_rounded
                    : Icons.auto_awesome_rounded,
                color: accent,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  action.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Fynx AI asked to make this change. Nothing is saved until you confirm.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                for (final detail in action.details)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            detail.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.textTheme.bodySmall?.color
                                  ?.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            detail.value,
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: accent),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(
                      action.confirmLabel,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
