import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../config/themes/app_colors.dart';

/// The horizontal strip of shortcuts under the spend card.
///
/// Lifted out of [DashboardPage], which was 715 lines (audit M9). The list
/// is data now rather than seven copies of the same widget call.
class QuickActionsRow extends StatelessWidget {
  const QuickActionsRow({super.key});

  static const List<_Action> _actions = [
    _Action(Icons.payments_rounded, 'Income', Colors.green, Routes.income),
    _Action(
      Icons.account_balance_wallet_rounded,
      'Balance',
      Colors.teal,
      Routes.balance,
    ),
    _Action(Icons.history_rounded, 'History', Colors.blue, Routes.history),
    _Action(Icons.pie_chart_rounded, 'Budget', Colors.orange, Routes.budgets),
    // `go`, not `push`: Messages is a tab of the shell, not a page on top.
    _Action(
      Icons.sms_rounded,
      'Add via SMS',
      Colors.purple,
      Routes.messages,
      replacesStack: true,
    ),
    _Action(
      Icons.bar_chart_rounded,
      'Analytics',
      Colors.indigo,
      Routes.analytics,
    ),
    _Action(
      Icons.grid_view_rounded,
      'See All',
      AppColors.neon,
      Routes.quickActions,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (final action in _actions) ...[
            if (action != _actions.first) const SizedBox(width: 12),
            QuickActionTile(
              icon: action.icon,
              label: action.label,
              color: action.color,
              onTap: () => action.replacesStack
                  ? context.go(action.route)
                  : context.push(action.route),
            ),
          ],
        ],
      ),
    );
  }
}

class _Action {
  const _Action(
    this.icon,
    this.label,
    this.color,
    this.route, {
    this.replacesStack = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final String route;

  /// Whether tapping replaces the navigation stack rather than pushing.
  final bool replacesStack;
}

/// One shortcut: an icon in a rounded tile with its name under it.
class QuickActionTile extends StatefulWidget {
  const QuickActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    required this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  State<QuickActionTile> createState() => _QuickActionTileState();
}

class _QuickActionTileState extends State<QuickActionTile> {
  bool _isTapped = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark
        ? AppColors.textOnDarkMuted
        : AppColors.textOnLightMuted;

    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isTapped = true),
        onTapUp: (_) => setState(() => _isTapped = false),
        onTapCancel: () => setState(() => _isTapped = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isTapped ? 0.95 : 1.0,
          duration: const Duration(milliseconds: 100),
          child: SizedBox(
            width: 76,
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF131A21) : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF1E272E)
                          : const Color(0xFFE2E8F0),
                      width: isDark ? 1 : 1.5,
                    ),
                    boxShadow: [
                      if (!isDark)
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                    ],
                    gradient: isDark
                        ? null
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Colors.white, Color(0xFFF8FAFC)],
                          ),
                  ),
                  child: Center(
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: widget.color.withValues(
                          alpha: isDark ? 0.1 : 0.08,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        widget.icon,
                        size: 24,
                        color: widget.color.withValues(
                          alpha: isDark ? 0.9 : 0.85,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // The tile is a fixed 76 wide, so a long label at a large
                // system font has to be allowed to wrap (audit M12).
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: muted,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
