import 'package:flutter/material.dart';

import '../../../../core/services/settings_service.dart';

/// Picks what Fynx does with a transaction it reads out of an incoming SMS
/// (audit M14).
///
/// Only shown while automatic capture is on: it is a choice about something
/// that is not happening otherwise.
class SmsCaptureModeTile extends StatelessWidget {
  const SmsCaptureModeTile({
    required this.mode,
    required this.onChanged,
    super.key,
  });

  final SmsCaptureMode mode;
  final ValueChanged<SmsCaptureMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'WHEN A TRANSACTION IS FOUND',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 8),
          _ModeChoice(
            label: 'Ask me first',
            description:
                'A notification offers Approve or Delete. Your balance does '
                'not change until you approve.',
            selected: mode == SmsCaptureMode.askFirst,
            onTap: () => onChanged(SmsCaptureMode.askFirst),
          ),
          const SizedBox(height: 8),
          _ModeChoice(
            label: 'Log it straight away',
            description:
                'The transaction is added at once and you are told. You can '
                'delete it afterwards like any other.',
            selected: mode == SmsCaptureMode.autoAdd,
            onTap: () => onChanged(SmsCaptureMode.autoAdd),
          ),
        ],
      ),
    );
  }
}

class _ModeChoice extends StatelessWidget {
  const _ModeChoice({
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // One of two, so a radio is the honest control: a screen reader is told
    // it is part of a set and which one is chosen.
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? theme.colorScheme.primary : theme.dividerColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
