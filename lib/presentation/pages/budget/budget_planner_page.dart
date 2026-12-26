import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/budget/budget_bloc.dart';
import '../../bloc/budget/budget_event.dart';
import '../../bloc/budget/budget_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_state.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_state.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../../domain/entities/budget.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import 'package:penny/core/money/money.dart';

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
    final isDark = theme.brightness == Brightness.dark;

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
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16, top: 10, bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C252E)
                    : const Color(0xFFE7F6EE),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    _getCurrentMonthName(),
                    style: TextStyle(
                      color: isDark
                          ? AppColors.textOnDark
                          : const Color(0xFF101828),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: isDark
                        ? AppColors.textOnDarkMuted
                        : const Color(0xFF101828),
                  ),
                ],
              ),
            ),
          ],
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

            final totalLimitMinor = state.budgets.fold<int>(
              0,
              (total, b) => total + b.limitMinor,
            );
            final totalSpentMinor = state.budgets.fold<int>(
              0,
              (total, b) => total + b.spentMinor,
            );

            final user = context.watch<AuthBloc>().state.user;
            final incomeMinor = user.monthlyIncomeMinor ?? 0;

            return RefreshIndicator(
              onRefresh: () async => _loadBudgets(),
              color: AppColors.neon,
              // Header, then a built list of category cards, then the add
              // button — the cards are created as they scroll in (audit H6).
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SummaryCard(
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
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  if (state.budgets.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 60),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.pie_chart_outline_rounded,
                                  size: 64,
                                  color: isDark
                                      ? Colors.white10
                                      : Colors.black12,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No budgets set yet.\nAdd one to start tracking!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.textOnDarkMuted
                                        : AppColors.textOnLightMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.builder(
                        itemCount: state.budgets.length,
                        itemBuilder: (context, index) {
                          final budget = state.budgets[index];
                          return _BudgetCategoryCard(
                            key: ValueKey<String>(budget.id),
                            budget: budget,
                            onDelete: () => _confirmDelete(context, budget),
                          );
                        },
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                    sliver: SliverToBoxAdapter(
                      child: _AddBudgetButton(
                        onTap: () => _showAddBudgetDialog(context),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  String _getCurrentMonthName() {
    final now = DateTime.now();
    const months = [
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
    return months[now.month - 1];
  }

  void _confirmDelete(BuildContext context, BudgetEntity budget) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardTheme.color,
        title: const Text(
          'Delete Budget',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text('Remove the ${budget.category} budget?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<BudgetBloc>().add(DeleteBudgetRequested(budget.id));
              Navigator.pop(ctx);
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

  void _showAddBudgetDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddBudgetSheet(),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  /// All in minor units (paise). See [Money].
  final int totalLimitMinor;
  final int totalSpentMinor;
  final int incomeMinor;

  const _SummaryCard({
    required this.totalLimitMinor,
    required this.totalSpentMinor,
    this.incomeMinor = 0,
  });

  @override
  Widget build(BuildContext context) {
    final remainingMinor = totalLimitMinor - totalSpentMinor;
    final progress = totalLimitMinor > 0
        ? (totalSpentMinor / totalLimitMinor)
        : 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: AppColors.neon,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.neon.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Remaining Budget',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text(
                'PKR',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                Money.format(remainingMinor),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 10,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Limit: ${Money.format(totalLimitMinor)}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (incomeMinor > 0)
                Text(
                  'Income: ${Money.format(incomeMinor)}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BudgetCategoryCard extends StatelessWidget {
  final BudgetEntity budget;
  final VoidCallback onDelete;

  const _BudgetCategoryCard({
    super.key,
    required this.budget,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final Color progressColor = budget.isExceeded
        ? AppColors.danger
        : (budget.isApproaching ? AppColors.warning : AppColors.neon);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131A21) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? const Color(0xFF1E272E) : const Color(0xFFF1F5F9),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                budget.category,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                tooltip: 'Delete this budget',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: isDark
                      ? AppColors.textOnDarkMuted
                      : AppColors.textOnLightMuted,
                  size: 20,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: budget.progress.clamp(0.0, 1.0),
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'PKR ${Money.format(budget.spentMinor)} ',
                      style: TextStyle(
                        color: isDark ? Colors.white : const Color(0xFF101828),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    TextSpan(
                      text: 'spent',
                      style: TextStyle(
                        color: isDark
                            ? AppColors.textOnDarkMuted
                            : AppColors.textOnLightMuted,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Limit: ${Money.format(budget.limitMinor)}',
                style: TextStyle(
                  color: isDark
                      ? AppColors.textOnDarkMuted
                      : AppColors.textOnLightMuted,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddBudgetButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddBudgetButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark
                ? AppColors.neon.withValues(alpha: 0.2)
                : AppColors.neon.withValues(alpha: 0.15),
            style: BorderStyle.solid,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.neon,
              size: 20,
            ),
            const SizedBox(width: 8),
            const Text(
              'Add New Category Budget',
              style: TextStyle(
                color: AppColors.neon,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddBudgetSheet extends StatefulWidget {
  const _AddBudgetSheet();

  @override
  State<_AddBudgetSheet> createState() => _AddBudgetSheetState();
}

class _AddBudgetSheetState extends State<_AddBudgetSheet> {
  String? _selectedCategory;
  final TextEditingController _limitController = TextEditingController();

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        26,
        12,
        26,
        26 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : Colors.black12,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'New Budget',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 24),
          Text(
            'Category',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          BlocBuilder<CategoryBloc, CategoryState>(
            builder: (context, state) {
              final categories = state.categories;
              if (categories.isEmpty) return const SizedBox();

              // Ensure selected is valid
              if (_selectedCategory == null ||
                  !categories.any((c) => c.name == _selectedCategory)) {
                if (categories.isNotEmpty) {
                  _selectedCategory = categories.first.name;
                }
              }

              return DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                items: categories
                    .map(
                      (c) =>
                          DropdownMenuItem(value: c.name, child: Text(c.name)),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedCategory = v!),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: isDark ? const Color(0xFF131A21) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          Text(
            'Monthly Limit (PKR)',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _limitController,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              filled: true,
              fillColor: isDark ? const Color(0xFF131A21) : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton(
              onPressed: () {
                final limitMinor = Money.tryParse(_limitController.text) ?? 0;
                final category = _selectedCategory;

                if (limitMinor > 0 && category != null) {
                  final budget = BudgetEntity(
                    id: '',
                    category: category,
                    limitMinor: limitMinor,
                    spentMinor: 0,
                  );
                  context.read<BudgetBloc>().add(SaveBudgetRequested(budget));
                  Navigator.pop(context);
                } else if (category == null) {
                  AppToast.warning(context, 'Please select a category.');
                }
              },
              child: const Text(
                'Set Budget',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
