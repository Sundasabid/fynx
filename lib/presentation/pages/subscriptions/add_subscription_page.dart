// Audit reference: AUDIT_REPORT.md — H22 (a form that refused itself with one
// vague word, popped before it knew whether the save worked, and wrote to its
// own state from `build`), M9 (456-line screen) and H8 (no widget test).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../core/money/money.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../domain/entities/subscription.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/subscription/subscription_bloc.dart';
import '../../bloc/subscription/subscription_event.dart';
import '../../bloc/subscription/subscription_state.dart';
import 'widgets/activate_radar_button.dart';
import 'widgets/ambient_glow.dart';
import 'widgets/radar_app_bar.dart';
import 'widgets/subscription_amount_field.dart';
import 'widgets/subscription_form_card.dart';

class AddSubscriptionPage extends StatefulWidget {
  const AddSubscriptionPage({super.key});

  @override
  State<AddSubscriptionPage> createState() => _AddSubscriptionPageState();
}

class _AddSubscriptionPageState extends State<AddSubscriptionPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();

  DateTime _dueDate = DateTime.now();
  BillingCycle _cycle = BillingCycle.monthly;

  /// The category the person picked, if they picked one.
  ///
  /// Null until then, and never written from `build`: the old page assigned
  /// to this field inside its own `build` method whenever the list did not
  /// hold the current value, which is a write during layout and the sort of
  /// thing that shows up later as a frame that renders twice (CLAUDE.md §1).
  String? _chosenCategory;

  bool _saving = false;

  /// What to fall back to when the account has no categories yet.
  static const String _defaultCategory = 'Utilities';

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      // A month back, so a bill already overdue can be entered as it stands.
      firstDate: DateTime(now.year, now.month, now.day - 30),
      lastDate: DateTime(now.year + 5, now.month, now.day),
    );
    if (picked != null && mounted) setState(() => _dueDate = picked);
  }

  void _submit(String category) {
    // Validate first: a blank name, a blank amount and an amount of nothing
    // used to end in the same five words, "Please enter valid details!",
    // beside no field in particular (CLAUDE.md §9).
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amountMinor = Money.tryParse(_amountController.text);
    // The old page fell through `Money.tryParse(...) ?? 0` and would have
    // saved a subscription that bills nothing.
    if (amountMinor == null || amountMinor <= 0) return;

    setState(() => _saving = true);
    context.read<SubscriptionBloc>().add(
      AddSubscriptionRequested(
        SubscriptionEntity(
          id: const Uuid().v4(),
          name: _nameController.text.trim(),
          amountMinor: amountMinor,
          nextDueDate: _dueDate,
          cycle: _cycle,
          category: category,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = context
        .watch<CategoryBloc>()
        .state
        .categories
        .map((category) => category.name)
        .toList(growable: false);
    final categories = names.isEmpty ? const [_defaultCategory] : names;
    final category = categories.contains(_chosenCategory)
        ? _chosenCategory!
        : categories.first;

    return BlocListener<SubscriptionBloc, SubscriptionState>(
      listenWhen: (previous, current) =>
          previous.actionSuccess != current.actionSuccess ||
          previous.failure != current.failure,
      listener: (context, state) {
        if (state.actionSuccess) {
          Navigator.of(context).pop();
          return;
        }
        final message = state.errorMessage;
        if (message != null) {
          // The page used to pop the moment the event was dispatched, so a
          // save that failed left no subscription and said nothing at all.
          setState(() => _saving = false);
          AppToast.error(context, message);
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        extendBodyBehindAppBar: true,
        appBar: const RadarAppBar(title: 'NEW RADAR ITEM'),
        body: Stack(
          children: [
            const AmbientGlow(),
            SafeArea(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 20),
                      SubscriptionAmountField(controller: _amountController),
                      const SizedBox(height: 48),
                      SubscriptionFormCard(
                        nameController: _nameController,
                        cycle: _cycle,
                        onCycleChanged: (value) =>
                            setState(() => _cycle = value),
                        categories: categories,
                        category: category,
                        onCategoryChanged: (value) =>
                            setState(() => _chosenCategory = value),
                        dueDate: _dueDate,
                        onPickDate: _pickDate,
                      ),
                      const SizedBox(height: 48),
                      ActivateRadarButton(
                        saving: _saving,
                        onPressed: () => _submit(category),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
