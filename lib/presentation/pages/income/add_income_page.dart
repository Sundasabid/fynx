import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:uuid/uuid.dart';
import 'package:penny/core/money/money.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/transaction.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_event.dart';
import '../../bloc/category/category_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import '../../../core/widgets/forms/amount_display.dart';
import '../../../core/widgets/forms/amount_sheet.dart';
import '../../../core/widgets/forms/category_picker.dart';
import '../../../core/widgets/forms/form_fields.dart';
import '../../../core/widgets/forms/payment_method_tabs.dart';
import '../../../core/widgets/forms/transaction_date_field.dart';
import '../../widgets/account_currency.dart';

class AddIncomePage extends StatefulWidget {
  const AddIncomePage({super.key});

  @override
  State<AddIncomePage> createState() => _AddIncomePageState();
}

class _AddIncomePageState extends State<AddIncomePage> {
  final TextEditingController _merchantCtrl = TextEditingController();

  /// In minor units (paise). See [Money].
  int _amountMinor = 0;
  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = 'Salary';
  String _paymentMethod = 'Bank';

  @override
  void dispose() {
    _merchantCtrl.dispose();
    super.dispose();
  }

  void _saveIncome() {
    final merchant = _merchantCtrl.text.trim();
    if (_amountMinor <= 0) {
      AppToast.warning(context, 'Enter a valid amount.');
      return;
    }
    if (merchant.isEmpty) {
      AppToast.warning(context, 'Enter source / title.');
      return;
    }

    final tx = TransactionEntity(
      // A device-side UUID, so an id made offline can never collide with
      // another device's (audit M5).
      id: const Uuid().v4(),
      merchant: merchant,
      category: _selectedCategory,
      amountMinor: _amountMinor,
      dateTime: _selectedDate,
      paymentMethod: _paymentMethod,
      isIncome: true,
      source: TransactionSource.manual,
      receiptId: null,
    );

    context.read<TransactionBloc>().add(AddTransactionRequested(tx));
  }

  Future<void> _pickDate() async {
    final picked = await pickTransactionDate(context, initial: _selectedDate);
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _openAmountSheet() async {
    final result = await showAmountSheet(
      context,
      initialMinor: _amountMinor,
      title: 'Income Amount',
      // A tap handler, not a build: `select` is not allowed here.
      currencyCode: context.currencyCodeOnce,
    );
    if (result != null) setState(() => _amountMinor = result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocListener<TransactionBloc, TransactionState>(
      listenWhen: (p, c) => p.addSuccess != c.addSuccess,
      listener: (context, state) {
        if (state.addSuccess) {
          Navigator.of(context).pop(); // Back to where we came from
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            children: [
              Row(
                children: [
                  PennyIconCircleButton(
                    icon: Icons.close_rounded,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  // One Expanded, not two Spacers around a bare Text:
                  // at a large system font the title took its full
                  // single-line width and pushed the close button off the
                  // left (audit M12).
                  Expanded(
                    child: Text(
                      'New Income',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              const SizedBox(height: 24),
              AmountDisplay(
                amountMinor: _amountMinor,
                onTap: _openAmountSheet,
                label: 'Amount',
                currencyCode: context.currencyCode,
              ),
              const SizedBox(height: 24),
              FieldLabel('Source / Title'),
              const SizedBox(height: 10),
              TextField(
                controller: _merchantCtrl,
                decoration: fynxFieldDecoration(
                  theme,
                  icon: Icons.source_rounded,
                ),
              ),
              const SizedBox(height: 20),
              FieldLabel('Category'),
              const SizedBox(height: 10),
              BlocBuilder<CategoryBloc, CategoryState>(
                builder: (context, state) => CategoryPicker(
                  names: [for (final c in state.categories) c.name],
                  status: switch (state.status) {
                    CategoryStatus.error => CategoryPickerStatus.failed,
                    CategoryStatus.loaded => CategoryPickerStatus.ready,
                    _ => CategoryPickerStatus.loading,
                  },
                  errorMessage: state.errorMessage,
                  onRetry: () => context.read<CategoryBloc>().add(
                    LoadCategoriesRequested(),
                  ),
                  selected: _selectedCategory,
                  icon: Icons.category_rounded,
                  onChanged: (name) => setState(() => _selectedCategory = name),
                ),
              ),
              const SizedBox(height: 20),
              FieldLabel('Date'),
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: fynxFieldDecoration(
                    theme,
                    icon: Icons.calendar_today_rounded,
                  ),
                  child: Text(
                    transactionDateLabel(_selectedDate),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FieldLabel('Deposit To'),
              const SizedBox(height: 12),
              PaymentMethodTabs(
                options: const ['Cash', 'Bank', 'Digital'],

                value: _paymentMethod,
                onChanged: (v) => setState(() => _paymentMethod = v),
              ),
              const SizedBox(height: 32),
              BlocBuilder<TransactionBloc, TransactionState>(
                builder: (context, state) {
                  return Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.neon.withValues(alpha: 0.2),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      height: 64,
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: state.isLoading ? null : _saveIncome,
                        child: state.isLoading
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : const Text(
                                'Save Income',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 18,
                                ),
                              ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
