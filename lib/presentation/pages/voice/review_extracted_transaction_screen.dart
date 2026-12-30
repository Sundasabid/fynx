// Audit reference: AUDIT_REPORT.md — H23 (a notes box that threw away what
// was typed in it, a save that said nothing when it failed, and a date the
// extraction could put in the future, which crashed the picker), M9 (349-line
// screen) and H8 (no widget test).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/routes.dart';
import '../../../core/money/money.dart';
import '../../../core/utils/voice_category_matcher.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../data/models/voice/extracted_transaction.dart';
import '../../../domain/entities/transaction.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import 'widgets/review_date_field.dart';
import 'widgets/review_form.dart';

/// Checks a spoken transaction before it is written.
///
/// Nothing reaches the ledger from here without the person seeing it: speech
/// recognition is wrong often enough, in more than one language, that writing
/// straight from it would be putting guesses in someone's accounts.
class ReviewExtractedTransactionScreen extends StatefulWidget {
  const ReviewExtractedTransactionScreen({required this.extracted, super.key});

  final ExtractedTransaction extracted;

  @override
  State<ReviewExtractedTransactionScreen> createState() =>
      _ReviewExtractedTransactionScreenState();
}

class _ReviewExtractedTransactionScreenState
    extends State<ReviewExtractedTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _merchantController;

  String? _category;
  late String _paymentMethod;
  late bool _isIncome;
  late DateTime _date;
  bool _saving = false;

  final String _voiceRecordId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    final extracted = widget.extracted;

    // The server answers in paise and guarantees the amount, so the field
    // starts filled and the person checks it rather than typing it.
    _amountController = TextEditingController(
      text: Money.toInput(extracted.amountMinor),
    );
    _merchantController = TextEditingController(text: extracted.merchant ?? '');

    final categories = context.read<CategoryBloc>().state.categories;
    _category = matchVoiceCategory(extracted.categoryGuess, categories);
    _paymentMethod =
        matchVoicePaymentMethod(extracted.paymentMethodGuess) ?? 'Cash';
    _isIncome = extracted.isIncome;
    // No date said is the usual case, and today is the right default for a
    // transaction someone is recording as it happens. Held inside the range
    // the picker accepts: the model can answer with a date in the future,
    // and a transaction cannot have happened then (audit H23).
    _date = ReviewDateField.clamp(extracted.dateTime ?? DateTime.now());
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amountMinor = Money.tryParse(_amountController.text);
    if (amountMinor == null || amountMinor <= 0) return;

    setState(() => _saving = true);

    // The one write there is. Dashboard, History and Budgets all read from
    // here, and the transaction and its budget move together in a single
    // server-side transaction (audit C5). The BlocListener below navigates
    // away once it succeeds.
    //
    // There used to be a second, best-effort copy of this sent to the old
    // backend for the voice feature's own records. It is gone with the rest
    // of that backend: two places holding the same transaction is two places
    // to disagree, and this is the one the app actually reads.
    context.read<TransactionBloc>().add(
      AddTransactionRequested(
        TransactionEntity(
          id: 'tx_$_voiceRecordId',
          merchant: _merchantController.text.trim(),
          category: _category ?? 'Others',
          amountMinor: amountMinor,
          dateTime: _date,
          paymentMethod: _paymentMethod,
          isIncome: _isIncome,
          source: TransactionSource.voice,
          voiceRecordId: _voiceRecordId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<CategoryBloc>().state.categories;

    return BlocListener<TransactionBloc, TransactionState>(
      listenWhen: (previous, current) =>
          previous.addSuccess != current.addSuccess ||
          previous.failure != current.failure,
      listener: (context, state) {
        if (state.addSuccess) {
          context.go(Routes.history);
          return;
        }
        final message = state.errorMessage;
        if (message != null) {
          // A failed write used to leave the person here with the button
          // ready again and not a word about what happened, after they had
          // already recorded, reviewed and confirmed it (audit H2).
          setState(() => _saving = false);
          AppToast.error(context, message);
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(title: const Text('Confirm Transaction')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ReviewForm(
              confidence: widget.extracted.confidence,
              transcript: widget.extracted.transcript,
              amountController: _amountController,
              merchantController: _merchantController,
              categories: categories,
              category: _category,
              onCategoryChanged: (value) => setState(() => _category = value),
              paymentMethod: _paymentMethod,
              onPaymentMethodChanged: (value) =>
                  setState(() => _paymentMethod = value),
              isIncome: _isIncome,
              onTypeChanged: (value) => setState(() => _isIncome = value),
              date: _date,
              onDateChanged: (value) => setState(() => _date = value),
              saving: _saving,
              onSave: _save,
            ),
          ),
        ),
      ),
    );
  }
}
