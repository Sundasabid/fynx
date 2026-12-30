import 'package:flutter/material.dart';

import '../../../../domain/entities/debt.dart';

/// Lent or borrowed: which way the money went.
///
/// Was a pair of [GestureDetector]s, so neither rippled and a screen reader
/// was told nothing — not that they were buttons, nor which of the two was
/// chosen, on the control that decides whether this entry means the person
/// is owed money or owes it (audit H19).
class DebtTypeSelector extends StatelessWidget {
  const DebtTypeSelector({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final DebtType selected;
  final ValueChanged<DebtType> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TypeButton(
              label: 'LENDED',
              semanticLabel: 'Lent — they owe me',
              accent: Colors.greenAccent,
              isSelected: selected == DebtType.lended,
              onTap: () => onChanged(DebtType.lended),
            ),
          ),
          Expanded(
            child: _TypeButton(
              label: 'BORROWED',
              semanticLabel: 'Borrowed — I owe them',
              accent: Colors.orangeAccent,
              isSelected: selected == DebtType.borrowed,
              onTap: () => onChanged(DebtType.borrowed),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeButton extends StatelessWidget {
  const _TypeButton({
    required this.label,
    required this.semanticLabel,
    required this.accent,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final Color accent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Semantics(
      label: semanticLabel,
      button: true,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            // 48 high whatever the font does, so it stays tappable
            // (CLAUDE.md §11).
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? accent.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? accent.withValues(alpha: 0.3)
                    : Colors.transparent,
              ),
            ),
            child: Center(
              child: ExcludeSemantics(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isSelected
                        ? accent
                        // Not white24: a label nobody can read is not a
                        // choice anybody can make (CLAUDE.md §11 contrast).
                        : (isDark ? Colors.white70 : Colors.black54),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
