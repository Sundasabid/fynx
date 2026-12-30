import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/money/money.dart';
import '../../../core/utils/sms_forward_process_helper.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/forms/category_picker.dart';
import '../../../domain/entities/parsed_sms.dart';
import '../../../domain/repositories/forwarded_sms_repository.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_event.dart';
import '../../bloc/category/category_state.dart';
import '../../bloc/forwarded_sms/parse_sms_cubit.dart';
import '../../bloc/forwarded_sms/parse_sms_state.dart';
import 'widgets/sms_paste_view.dart';
import 'widgets/sms_review_view.dart';

/// Paste a forwarded bank SMS, let the server read it, correct what it read.
class AddSmsTransactionPage extends StatelessWidget {
  const AddSmsTransactionPage({super.key, this.prefillText});

  /// Pre-filled text, e.g. from the OS share sheet.
  final String? prefillText;

  @override
  Widget build(BuildContext context) {
    // Scoped to this screen: one message belongs to one visit to it.
    return BlocProvider<ParseSmsCubit>(
      create: (_) =>
          ParseSmsCubit(smsRepository: context.read<ForwardedSmsRepository>()),
      child: AddSmsTransactionView(prefillText: prefillText),
    );
  }
}

/// The screen's body, under the page that owns its cubit.
///
/// Public so a widget test can put each stage on screen without a model call.
class AddSmsTransactionView extends StatefulWidget {
  const AddSmsTransactionView({super.key, this.prefillText});

  final String? prefillText;

  @override
  State<AddSmsTransactionView> createState() => _AddSmsTransactionViewState();
}

class _AddSmsTransactionViewState extends State<AddSmsTransactionView> {
  late final TextEditingController _rawTextController;

  /// The reading, as the user may have edited it. The parse itself lives in
  /// the cubit; these are form state, which is the screen's own.
  final _merchantController = TextEditingController();
  final _amountController = TextEditingController();
  String? _selectedCategory;
  bool _isIncome = false;
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    _rawTextController = TextEditingController(text: widget.prefillText ?? '');
    final parsed = context.read<ParseSmsCubit>().state.parsed;
    if (parsed != null) _seedFrom(parsed, notify: false);
  }

  @override
  void dispose() {
    _rawTextController.dispose();
    _merchantController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  /// Fills the form from a reading.
  ///
  /// Every field comes off a typed [ParsedSms]. This used to read
  /// `data['merchantName']`, `data['amount']` and `data['date']` out of a raw
  /// map — none of which the API sends — so the form showed "Unknown
  /// Merchant", nothing, and today, for every message.
  void _seedFrom(ParsedSms parsed, {bool notify = true}) {
    _merchantController.text = parsed.merchant;
    // Minor units all the way from the API; toInput is the inverse of what
    // the field's own parse does.
    _amountController.text = Money.toInput(parsed.amountMinor);
    _selectedCategory = parsed.category.isEmpty ? null : parsed.category;
    _isIncome = parsed.isIncome;
    _date = parsed.dateTime;
    if (notify) setState(() {});
  }

  void _confirm() {
    final amountMinor = Money.tryParse(_amountController.text) ?? 0;
    final merchant = _merchantController.text.trim();
    final category = _selectedCategory;

    if (amountMinor <= 0 || merchant.isEmpty) {
      AppToast.warning(context, 'Amount and merchant name are required.');
      return;
    }
    if (category == null || category.isEmpty) {
      AppToast.warning(context, 'Please pick a category.');
      return;
    }

    SmsForwardProcessHelper.confirmAndSave(
      context,
      rawText: _rawTextController.text.trim(),
      merchantName: merchant,
      amountMinor: amountMinor,
      category: category,
      isIncome: _isIncome,
      dateTime: _date,
    );

    AppToast.success(context, 'Transaction saved!');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add via SMS')),
      body: SafeArea(
        child: BlocConsumer<ParseSmsCubit, ParseSmsState>(
          listenWhen: (previous, current) =>
              current.parsed != null && current.parsed != previous.parsed,
          listener: (context, state) => _seedFrom(state.parsed!),
          builder: (context, state) => switch (state.stage) {
            ParseSmsStage.review => _ReviewStage(
              merchantController: _merchantController,
              amountController: _amountController,
              selectedCategory: _selectedCategory,
              onCategoryChanged: (name) =>
                  setState(() => _selectedCategory = name),
              isIncome: _isIncome,
              onIsIncomeChanged: (value) => setState(() => _isIncome = value),
              date: _date,
              onDateChanged: (picked) => setState(() => _date = picked),
              onBack: context.read<ParseSmsCubit>().reset,
              onConfirm: _confirm,
            ),
            _ => SmsPasteView(
              controller: _rawTextController,
              isWorking: state.isWorking,
              errorMessage: state.errorMessage,
              onParse: state.isWorking
                  ? null
                  : () => context.read<ParseSmsCubit>().parse(
                      _rawTextController.text,
                    ),
            ),
          },
        ),
      ),
    );
  }
}

/// The review stage, with the user's categories read in around it.
class _ReviewStage extends StatelessWidget {
  const _ReviewStage({
    required this.merchantController,
    required this.amountController,
    required this.selectedCategory,
    required this.onCategoryChanged,
    required this.isIncome,
    required this.onIsIncomeChanged,
    required this.date,
    required this.onDateChanged,
    required this.onBack,
    required this.onConfirm,
  });

  final TextEditingController merchantController;
  final TextEditingController amountController;
  final String? selectedCategory;
  final ValueChanged<String> onCategoryChanged;
  final bool isIncome;
  final ValueChanged<bool> onIsIncomeChanged;
  final DateTime date;
  final ValueChanged<DateTime> onDateChanged;
  final VoidCallback onBack;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CategoryBloc, CategoryState>(
      builder: (context, categories) {
        final status = switch (categories.status) {
          CategoryStatus.error => CategoryPickerStatus.failed,
          CategoryStatus.loaded => CategoryPickerStatus.ready,
          _ => CategoryPickerStatus.loading,
        };

        final names = [for (final c in categories.categories) c.name];
        // The parser answers with one of this user's own categories, but one
        // deleted since would otherwise vanish from the form and take the
        // user's choice with it. Only once the list is in, though: adding it
        // to a list that is still loading, or that failed, would make the
        // picker look answered when it is not.
        final selected = selectedCategory;
        if (status == CategoryPickerStatus.ready &&
            selected != null &&
            selected.isNotEmpty &&
            !names.contains(selected)) {
          names.add(selected);
        }

        return SmsReviewView(
          merchantController: merchantController,
          amountController: amountController,
          categoryNames: names,
          categoryStatus: status,
          categoryError: categories.errorMessage,
          onCategoryRetry: () =>
              context.read<CategoryBloc>().add(LoadCategoriesRequested()),
          selectedCategory: selected,
          onCategoryChanged: onCategoryChanged,
          isIncome: isIncome,
          onIsIncomeChanged: onIsIncomeChanged,
          date: date,
          onDateChanged: onDateChanged,
          onBack: onBack,
          onConfirm: onConfirm,
        );
      },
    );
  }
}
