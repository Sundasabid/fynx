import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/chat_session.dart';

/// One past conversation in the list.
class SessionCard extends StatelessWidget {
  const SessionCard({
    super.key,
    required this.session,
    required this.onTap,
    required this.onRename,
    required this.onTogglePin,
    required this.onDelete,
  });

  final ChatSession session;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;

  static final DateFormat _day = DateFormat('d MMM');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs + 2,
      ),
      color: theme.cardTheme.color,
      elevation: session.isPinned ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: session.isPinned
            ? const BorderSide(color: AppColors.neon, width: 1.5)
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        leading: Container(
          padding: const EdgeInsets.all(AppSpacing.md - 2),
          decoration: BoxDecoration(
            color: AppColors.neon.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            session.isPinned
                ? Icons.push_pin_rounded
                : Icons.chat_bubble_outline_rounded,
            color: AppColors.neon,
            size: AppIconSize.sm,
          ),
        ),
        title: Text(
          session.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          // Pinned said twice in the title row and again in the icon; once
          // is enough, and the date is what tells two chats apart.
          session.isPinned
              ? 'Pinned • ${_day.format(session.updatedAt)}'
              : _day.format(session.updatedAt),
          style: theme.textTheme.bodySmall,
        ),
        trailing: PopupMenuButton<_SessionAction>(
          icon: const Icon(Icons.more_vert_rounded, size: AppIconSize.sm),
          tooltip: 'More for "${session.title}"',
          onSelected: (action) => switch (action) {
            _SessionAction.rename => onRename(),
            _SessionAction.pin => onTogglePin(),
            _SessionAction.delete => onDelete(),
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: _SessionAction.rename,
              child: _MenuRow(icon: Icons.edit_rounded, label: 'Rename'),
            ),
            PopupMenuItem(
              value: _SessionAction.pin,
              child: _MenuRow(
                icon: Icons.push_pin_rounded,
                label: session.isPinned ? 'Unpin chat' : 'Pin chat',
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: _SessionAction.delete,
              child: _MenuRow(
                icon: Icons.delete_outline_rounded,
                label: 'Delete',
                colour: AppColors.danger,
              ),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

enum _SessionAction { rename, pin, delete }

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.colour});

  final IconData icon;
  final String label;
  final Color? colour;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: colour),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(label, style: TextStyle(color: colour)),
        ),
      ],
    );
  }
}
