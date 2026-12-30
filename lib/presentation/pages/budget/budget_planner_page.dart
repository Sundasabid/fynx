import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/budget.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/budget/budget_bloc.dart';
import '../../bloc/budget/budget_event.dart';
import '../../bloc/budget/budget_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_state.dart';
import 'widgets/add_budget_button.dart';
import 'widgets/add_budget_sheet.dart';
import 'widgets/budget_category_card.dart';
import 'widgets/budget_summary_card.dart';
import '../../../config/themes/theme_surfaces.dart';

class BudgetPlannerPage extends StatefulWidget {
  const BudgetPlannerPage({super.key});

  @override
  State<BudgetPlannerPage> createState() => _BudgetPlannerPageState();
}

class _BudgetPlannerPageState extends State<BudgetPlannerPage> {
  @override
  void initState() {
    super.initState();
    _loadBudgets();
  }

  void _loadBudgets() {
    context.read<BudgetBloc>().add(LoadBudgetsRequested());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocListener<TransactionBloc, TransactionState>(
      listenWhen: (p, c) =>
          (p.addSuccess != c.addSuccess && c.addSuccess) ||
          (p.deleteSuccess != c.deleteSuccess && c.deleteSuccess),
      listener: (context, state) => _loadBudgets(),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: const PennyBackButton(),
          title: Text(
            'Budget Planner',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          actions: const [_MonthChip()],
        ),
        body: BlocBuilder<BudgetBloc, BudgetState>(
          builder: (context, state) {
            if (state.isLoading && state.budgets.isEmpty) {
              return const AppLoadingView(label: 'Loading budgets');
            }

            // A failed load used to leave the summary card reading zero, as
            // though the user had no budgets at all (audit H8).
            final error = state.errorMessage;
            if (error != null && state.budgets.isEmpty) {
              return AppErrorView(message: error, onRetry: _loadBudgets);
            }

            return _BudgetList(
              budgets: state.budgets,
              onDelete: (budget) => _confirmDelete(context, budget),
              onAdd: () => _showAddBudgetSheet(context),
            );
          },
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, BudgetEntity budget) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).cardTheme.color,
        title: const Text(
          'Delete Budget',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text('Remove the ${budget.category} budget?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<BudgetBloc>().add(DeleteBudgetRequested(budget.id));
              Navigator.pop(dialogContext);
            },
            child: const Text(
              'Delete',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddBudgetSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddBudgetSheet(),
    );
  }
}

/// Which month these budgets are for.
///
/// A label, not a control. It used to carry a dropdown chevron, which
/// promised a month picker the screen does not have.
class _MonthChip extends StatelessWidget {
  const _MonthChip();

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(right: AppSpacing.md, top: 10, bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).selectedSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.transparent,
        ),
      ),
      child: Text(
        _months[DateTime.now().month - 1],
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// The summary card, the per-category cards and the add button.
class _BudgetList extends StatelessWidget {
  const _BudgetList({
    required this.budgets,
    required this.onDelete,
    required this.onAdd,
  });

  final List<BudgetEntity> budgets;
  final void Function(BudgetEntity) onDelete;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final totalLimitMinor = budgets.fold<int>(
      0,
      (total, b) => total + b.limitMinor,
    );
    final totalSpentMinor = budgets.fold<int>(
      0,
      (total, b) => total + b.spentMinor,
    );
    final incomeMinor = context.select(
      (AuthBloc bloc) => bloc.state.user.monthlyIncomeMinor ?? 0,
    );

    return RefreshIndicator(
      onRefresh: () async =>
          context.read<BudgetBloc>().add(LoadBudgetsRequested()),
      color: AppColors.neon,
      // Header, then a built list of category cards, then the add button —
      // the cards are created as they scroll in (audit H6).
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BudgetSummaryCard(
                    totalLimitMinor: totalLimitMinor,
                    totalSpentMinor: totalSpentMinor,
                    incomeMinor: incomeMinor,
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Category Budgets',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: budgets.isEmpty
                ? const SliverToBoxAdapter(child: _NoBudgetsYet())
                : SliverList.builder(
                    itemCount: budgets.length,
                    itemBuilder: (context, index) {
                      final budget = budgets[index];
                      return BudgetCategoryCard(
                        key: ValueKey<String>(budget.id),
                        budget: budget,
                        onDelete: () => onDelete(budget),
                      );
                    },
                  ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            sliver: SliverToBoxAdapter(child: AddBudgetButton(onTap: onAdd)),
          ),
        ],
      ),
    );
  }
}

/// No budgets set, which is not an error: the add button is right below.
///
/// Not [AppEmptyView]: this sits inside the screen's own CustomScrollView,
/// and AppEmptyView is a scroll view itself.
class _NoBudgetsYet extends StatelessWidget {
  const _NoBudgetsYet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          children: [
            Icon(
              Icons.pie_chart_outline_rounded,
              size: AppIconSize.hero,
              color: muted?.withValues(alpha: 0.4),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No budgets set yet.\nAdd one to start tracking!',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
