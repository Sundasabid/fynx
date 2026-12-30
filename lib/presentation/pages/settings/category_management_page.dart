import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_event.dart';
import '../../bloc/category/category_state.dart';
import '../../../domain/entities/category.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/utils/category_icons.dart';
import '../../../core/widgets/penny_icon_button.dart';
import 'package:uuid/uuid.dart';
import '../../../config/themes/theme_surfaces.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';

class CategoryManagementPage extends StatelessWidget {
  final CategoryType type;
  final bool showAppBar;
  const CategoryManagementPage({
    super.key,
    this.type = CategoryType.expense,
    this.showAppBar = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: showAppBar
          ? AppBar(
              backgroundColor: theme.scaffoldBackgroundColor,
              elevation: 0,
              centerTitle: true,
              leading: const PennyBackButton(),
              title: Text(
                type == CategoryType.expense
                    ? 'Expense Categories'
                    : 'Income Categories',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(
                    Icons.restart_alt_rounded,
                    color: theme.colorScheme.onSurface,
                  ),
                  tooltip: 'Reset to Defaults',
                  onPressed: () {
                    // Confirm Reset
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text("Reset Categories?"),
                        content: const Text(
                          "This will delete all custom categories and restore defaults. This cannot be undone.",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text("Cancel"),
                          ),
                          TextButton(
                            onPressed: () {
                              context.read<CategoryBloc>().add(
                                ResetCategoriesRequested(),
                              );
                              Navigator.pop(ctx);
                            },
                            child: const Text(
                              "Reset",
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            )
          : null,
      body: BlocBuilder<CategoryBloc, CategoryState>(
        builder: (context, state) {
          if (state.status == CategoryStatus.loading) {
            return const AppLoadingView(label: 'Loading categories');
          }
          if (state.status == CategoryStatus.error) {
            // A failed load used to be a line of text with no way out of
            // it: no Retry, and nothing a screen reader called an error
            // (audit H8).
            return AppErrorView(
              message: state.errorMessage ?? 'Something went wrong.',
              onRetry: () =>
                  context.read<CategoryBloc>().add(LoadCategoriesRequested()),
            );
          }

          final categories = state.categories
              .where((c) => c.type == type)
              .toList();

          if (categories.isEmpty) {
            return const AppEmptyView(
              icon: Icons.category_outlined,
              title: 'No categories found.',
              message: 'Add one and it will be offered on every new entry.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: categories.length,
            separatorBuilder: (ctx, index) => const SizedBox(height: 12),
            itemBuilder: (ctx, index) {
              final cat = categories[index];
              final icon = CategoryIcons.fromCode(cat.iconCodePoint);
              final color =
                  int.tryParse(
                    cat.colorHex.replaceFirst('0x', ''),
                    radix: 16,
                  ) ??
                  0xFF9E9E9E;

              return Container(
                decoration: BoxDecoration(
                  color: theme.fieldSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Color(color).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: Color(color)),
                  ),
                  title: Text(
                    cat.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  trailing: cat.isDefault
                      ? const Icon(
                          Icons.lock_outline_rounded,
                          size: 20,
                          color: Colors.grey,
                        )
                      : IconButton(
                          tooltip: 'Delete this category',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.red,
                          ),
                          onPressed: () {
                            _confirmDelete(context, cat);
                          },
                        ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'category_management_fab',
        backgroundColor: AppColors.neon,
        onPressed: () {
          // Show Add Dialog
          _showAddCategoryDialog(context);
        },
        label: const Text(
          "New Category",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        icon: const Icon(Icons.add_rounded, color: Colors.white),
      ),
    );
  }

  void _confirmDelete(BuildContext context, CategoryEntity cat) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Category?"),
        content: Text("Are you sure you want to delete '${cat.name}'?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              context.read<CategoryBloc>().add(DeleteCategoryRequested(cat.id));
              Navigator.pop(ctx);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddCategoryDialog(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => const _AddCategoryDialog(),
    );
    if (name == null || !context.mounted) return;

    context.read<CategoryBloc>().add(
      AddCategoryRequested(
        CategoryEntity(
          // A device-side UUID, so an id made offline can never collide
          // with another device's (audit M5).
          id: const Uuid().v4(),
          name: name,
          iconCodePoint: '0xe5cd',
          // Blue for an expense, green for income.
          colorHex: type == CategoryType.expense ? '0xFF2196F3' : '0xFF4CAF50',
          type: type,
          isDefault: false,
        ),
      ),
    );
  }
}

/// Asks for the new category's name.
///
/// A widget of its own because the field's controller has to outlive the
/// builder and be disposed with the route: disposing it from the dialog's
/// `whenComplete` tore it down while the exit animation was still reading
/// it (audit M2, H8).
class _AddCategoryDialog extends StatefulWidget {
  const _AddCategoryDialog();

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  final TextEditingController _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Category'),
      content: TextField(
        controller: _nameCtrl,
        decoration: const InputDecoration(
          labelText: 'Category Name',
          hintText: 'e.g. Gym, Pets, Subscriptions',
        ),
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        // Dead while the name is empty, rather than silently doing
        // nothing when tapped.
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nameCtrl,
          builder: (_, value, _) => ElevatedButton(
            onPressed: value.text.trim().isEmpty ? null : _submit,
            child: const Text('Add'),
          ),
        ),
      ],
    );
  }
}
