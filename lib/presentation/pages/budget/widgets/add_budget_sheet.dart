import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/money/money.dart';
import '../../../../core/utils/validators.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/budget.dart';
import '../../../bloc/budget/budget_bloc.dart';
import '../../../bloc/budget/budget_event.dart';
import '../../../bloc/category/category_bloc.dart';
import '../../../bloc/category/category_state.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../widgets/account_currency.dart';

/// Set a monthly ceiling for one category.
///
/// Lifted out of [BudgetPlannerPage], which was 692 lines (audit M9), and
/// turned into a real form on the way: the limit field had no validation at
/// all, so "abc", "0" and an empty field each made Set Budget do nothing and
/// say nothing (audit M4, CLAUDE.md §9).
class AddBudgetSheet extends StatefulWidget {
  const AddBudgetSheet({super.key});

  @override
  State<AddBudgetSheet> createState() => _AddBudgetSheetState();
}

class _AddBudgetSheetState extends State<AddBudgetSheet> {
  final _formKey = GlobalKey<FormState>();
  final _limitController = TextEditingController();
  String? _selectedCategory;

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  /// The category to show as chosen, given what the account actually has.
  ///
  /// Derived rather than assigned: the old code wrote to `_selectedCategory`
  /// from inside a BlocBuilder's builder, which makes build() a function with
  /// a side effect (CLAUDE.md §1).
  String? _effectiveCategory(List<String> available) {
    if (available.isEmpty) return null;
    if (_selectedCategory != null && available.contains(_selectedCategory)) {
      return _selectedCategory;
    }
    return available.first;
  }

  void _submit(String? category) {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (category == null) return;

    final limitMinor = Money.tryParse(_limitController.text);
    if (limitMinor == null || limitMinor <= 0) return;

    context.read<BudgetBloc>().add(
      SaveBudgetRequested(
        BudgetEntity(
          id: '',
          category: category,
          limitMinor: limitMinor,
          spentMinor: 0,
        ),
      ),
    );
    Navigator.pop(context);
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
        AppSpacing.md,
        26,
        26 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: BlocBuilder<CategoryBloc, CategoryState>(
        builder: (context, categoryState) {
          final names = categoryState.categories
              .map((c) => c.name)
              .toList(growable: false);
          final category = _effectiveCategory(names);

          return Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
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
                const SizedBox(height: AppSpacing.lg),
                const Text(
                  'New Budget',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Category',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (category == null)
                  // The selector used to be replaced by an empty SizedBox
                  // here, leaving a limit field and a Set Budget button that
                  // warned "Please select a category" with nothing to select
                  // from (audit H8).
                  Text(
                    categoryState.status == CategoryStatus.loading
                        ? 'Loading your categories…'
                        : 'Add a category first — a budget is set against one '
                              'of them.',
                    style: theme.textTheme.bodySmall,
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    items: [
                      for (final name in names)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (value) =>
                        setState(() => _selectedCategory = value),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: isDark ? AppColors.darkSurface : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Monthly Limit (${context.currencyCode})',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _limitController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  validator: (value) =>
                      Validators.amount(value, label: 'A monthly limit'),
                  onFieldSubmitted: (_) => _submit(category),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: isDark ? AppColors.darkSurface : Colors.white,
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
                    // Nothing to set a budget against: the button says so by
                    // being disabled rather than by failing on tap.
                    onPressed: category == null
                        ? null
                        : () => _submit(category),
                    child: const Text(
                      'Set Budget',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
