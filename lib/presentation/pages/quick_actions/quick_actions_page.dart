import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/routes.dart';
import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../config/themes/theme_surfaces.dart';

/// One tile on the all-tools grid.
typedef _QuickAction = ({
  IconData icon,
  String label,
  Color color,
  String desc,
  String route,
});

/// Each tile names a route rather than holding a built page: the old list
/// constructed all eight screens up front, every time this page was opened
/// (audit M3).
const List<_QuickAction> _actions = [
  (
    icon: Icons.payments_rounded,
    label: 'Income',
    color: Colors.greenAccent,
    desc: 'Track earnings',
    route: Routes.income,
  ),
  (
    icon: Icons.account_balance_wallet_rounded,
    label: 'Balance',
    color: Colors.tealAccent,
    desc: 'Current wealth',
    route: Routes.balance,
  ),
  (
    icon: Icons.history_rounded,
    label: 'History',
    color: Colors.blueAccent,
    desc: 'View past logs',
    route: Routes.history,
  ),
  (
    icon: Icons.pie_chart_rounded,
    label: 'Budget',
    color: Colors.orangeAccent,
    desc: 'Plan spending',
    route: Routes.budgets,
  ),
  (
    icon: Icons.auto_awesome_rounded,
    label: 'Fynx AI',
    color: Colors.purpleAccent,
    desc: 'AI Coach',
    route: Routes.chat,
  ),
  (
    icon: Icons.people_alt_rounded,
    label: 'Debts',
    color: AppColors.neon,
    desc: 'Lend & Borrow',
    route: Routes.debts,
  ),
  (
    icon: Icons.radar_rounded,
    label: 'Radar',
    color: AppColors.warning,
    desc: 'Upcoming Bills',
    route: Routes.subscriptions,
  ),
  (
    icon: Icons.shield_rounded,
    label: 'Vault',
    color: Colors.orangeAccent,
    desc: 'Secure goals',
    route: Routes.vaults,
  ),
];

class QuickActionsPage extends StatelessWidget {
  const QuickActionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          "ALL TOOLS",
          style: TextStyle(
            letterSpacing: 4,
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Close',
          icon: Icon(
            Icons.close_rounded,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Financial Suite",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: Theme.of(context).ink.withValues(alpha: 0.3),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Expanded(
              child: GridView.builder(
                // By extent, not by a fixed ratio and column count: two
                // columns of 0.85 left the tile half a pixel short of its
                // own content at the default font, and nothing at all at a
                // large one. A tablet gets more columns for free (audit
                // H8, CLAUDE.md §11).
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  crossAxisSpacing: AppSpacing.lg,
                  mainAxisSpacing: AppSpacing.lg,
                  mainAxisExtent: 190,
                ),
                itemCount: _actions.length,
                itemBuilder: (context, index) {
                  final action = _actions[index];
                  return _GridActionCard(
                    key: ValueKey<String>(action.route),
                    icon: action.icon,
                    label: action.label,
                    color: action.color,
                    desc: action.desc,
                    onTap: () => context.push(action.route),
                    isDark: isDark,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String desc;
  final Color color;
  final VoidCallback onTap;
  final bool isDark;

  const _GridActionCard({
    super.key,
    required this.icon,
    required this.label,
    required this.desc,
    required this.color,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).ink.withValues(alpha: 0.04),
          // 32: intentional larger "hero" tile radius for this feature grid,
          // deliberately bigger than the standard AppRadius.lg surfaces.
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: color.withValues(alpha: 0.15), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.03),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Stack(
          children: [
            // GLOW EFFECT (Subtle)
            Positioned(
              right: -20,
              top: -20,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.05),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: color.withValues(alpha: 0.2)),
                    ),
                    child: Icon(icon, color: color, size: AppIconSize.lg),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Theme.of(context).colorScheme.onSurface,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      desc,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context).ink.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
