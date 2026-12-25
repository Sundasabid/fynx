import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../config/themes/app_colors.dart';
import '../../../core/utils/voice_category_matcher.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../data/models/voice/extracted_transaction.dart';
import '../../../data/services/supabase_functions_client.dart';
import '../../../data/services/voice_extraction_service.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/transaction.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/core/utils/app_logger.dart';
import 'package:penny/core/money/money.dart';

class ReviewExtractedTransactionScreen extends StatefulWidget {
  final ExtractedTransaction extracted;

  const ReviewExtractedTransactionScreen({super.key, required this.extracted});

  @override
  State<ReviewExtractedTransactionScreen> createState() =>
      _ReviewExtractedTransactionScreenState();
}

class _ReviewExtractedTransactionScreenState
    extends State<ReviewExtractedTransactionScreen> {
  late final TextEditingController _amountController;
  late final TextEditingController _merchantController;
  late final TextEditingController _notesController;

  String? _category;
  late String _paymentMethod;
  late bool _isIncome;
  late DateTime _date;

  final String _voiceRecordId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    final e = widget.extracted;

    _amountController = TextEditingController(
      // The extractor answers in major units, as the model read them
      // aloud; the field shows them for the user to correct.
      text: e.amount != null && e.amount! > 0
          ? Money.toInput(Money.fromMajor(e.amount!))
          : '',
    );
    _merchantController = TextEditingController(text: e.merchantOrPayee ?? '');
    _notesController = TextEditingController(text: e.notes ?? '');

    final categories = context.read<CategoryBloc>().state.categories;
    _category = matchVoiceCategory(e.categoryGuess, categories);
    _paymentMethod = matchVoicePaymentMethod(e.paymentMethodGuess) ?? 'Cash';
    _isIncome = e.isIncome;
    _date = _parseMentionedDate(e.dateMentioned) ?? DateTime.now();
  }

  DateTime? _parseMentionedDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _saveTransaction() async {
    final amountMinor = Money.tryParse(_amountController.text);
    if (amountMinor == null || amountMinor <= 0) {
      AppToast.warning(context, 'Please enter a valid amount.');
      return;
    }
    final merchant = _merchantController.text.trim();
    if (merchant.isEmpty) {
      AppToast.warning(context, 'Please enter who you paid or received from.');
      return;
    }

    final tx = TransactionEntity(
      id: 'tx_$_voiceRecordId',
      merchant: merchant,
      category: _category ?? 'Others',
      amountMinor: amountMinor,
      dateTime: _date,
      paymentMethod: _paymentMethod,
      isIncome: _isIncome,
      source: TransactionSource.voice,
      voiceRecordId: _voiceRecordId,
    );

    // This is the write that matters to the rest of the app — Dashboard,
    // History, and Budgets all read from here (via TransactionBloc ->
    // Firestore). The BlocListener below navigates away once it succeeds.
    context.read<TransactionBloc>().add(AddTransactionRequested(tx));

    // Best-effort mirror into Supabase's own transactions table via the
    // log-voice-transaction Edge Function (not a direct table insert — that
    // table has RLS enabled with no client-facing policies, since Fynx
    // authenticates with Firebase, not Supabase, so there's no auth.uid()
    // to write a real policy against). Failure here must never block the
    // save above — Firestore is the source of truth the app actually reads
    // from.
    //
    // Goes through SupabaseFunctionsClient so the request carries this
    // user's Firebase ID token. The function takes the uid from that
    // verified token and ignores the body (audit H1) — it used to trust a
    // `firebase_uid` field, which anyone holding the app's public anon key
    // could set to someone else's uid.
    if (VoiceExtractionService.isConfigured) {
      try {
        await SupabaseFunctionsClient.invoke(
          'log-voice-transaction',
          body: {
            // The Edge Function's own schema is in major units and is
            // not being changed, so convert on the way out.
            'amount': Money.toMajorDouble(amountMinor),
            'merchant_or_payee': merchant,
            'category': _category,
            'payment_method': _paymentMethod,
            'transaction_type': _isIncome ? 'credit' : 'debit',
            'date': _date.toIso8601String(),
            'notes': _notesController.text.trim(),
            'transcript': widget.extracted.transcript,
            'extraction_confidence': widget.extracted.confidence,
          },
        );
      } catch (e) {
        AppLogger.error('voice', 'mirror log failed (non-fatal)', e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = context.watch<CategoryBloc>().state.categories;

    return BlocListener<TransactionBloc, TransactionState>(
      listenWhen: (p, c) => p.addSuccess != c.addSuccess,
      listener: (context, state) {
        if (state.addSuccess) {
          context.go(Routes.history);
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(title: const Text('Confirm Transaction')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _confidenceBadge(widget.extracted.confidence),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '"${widget.extracted.transcript}"',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              _label('Amount *'),
              const SizedBox(height: 8),
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: 'Required'),
              ),
              const SizedBox(height: 16),

              _label('Who you paid / received from'),
              const SizedBox(height: 8),
              TextField(controller: _merchantController),
              const SizedBox(height: 16),

              _label('Category'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: categories.any((c) => c.name == _category) ? _category : null,
                hint: const Text('Select a category'),
                items: categories
                    .map((CategoryEntity c) => DropdownMenuItem(value: c.name, child: Text(c.name)))
                    .toList(),
                onChanged: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 16),

              _label('Payment method'),
              const SizedBox(height: 8),
              _PaymentMethodTabs(
                value: _paymentMethod,
                onChanged: (v) => setState(() => _paymentMethod = v),
              ),
              const SizedBox(height: 16),

              _label('Type'),
              const SizedBox(height: 8),
              _TransactionTypeTabs(
                isIncome: _isIncome,
                onChanged: (v) => setState(() => _isIncome = v),
              ),
              const SizedBox(height: 16),

              _label('Date'),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(),
                  child: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'),
                ),
              ),
              const SizedBox(height: 16),

              _label('Notes (optional)'),
              const SizedBox(height: 8),
              TextField(controller: _notesController, maxLines: 3),
              const SizedBox(height: 28),

              BlocBuilder<TransactionBloc, TransactionState>(
                builder: (context, state) {
                  return SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: state.isLoading ? null : _saveTransaction,
                      child: state.isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text(
                              'Save Transaction',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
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

  Widget _label(String text) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: isDark ? AppColors.textOnDarkMuted : AppColors.textOnLightMuted,
      ),
    );
  }

  Widget _confidenceBadge(double confidence) {
    final Color color = confidence >= 0.8
        ? AppColors.neon
        : confidence >= 0.5
            ? AppColors.warning
            : AppColors.danger;
    final String label = confidence >= 0.8
        ? 'High confidence'
        : confidence >= 0.5
            ? 'Medium confidence — please check'
            : 'Low confidence — please verify';
    return Chip(
      label: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
      backgroundColor: color.withValues(alpha: 0.12),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
    );
  }
}

class _PaymentMethodTabs extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _PaymentMethodTabs({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const options = ['Cash', 'Card', 'Online'];
    return Row(
      children: options.map((opt) {
        final selected = opt == value;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(opt),
              selected: selected,
              onSelected: (_) => onChanged(opt),
              selectedColor: AppColors.neon.withValues(alpha: 0.2),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.neon : null,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _TransactionTypeTabs extends StatelessWidget {
  final bool isIncome;
  final ValueChanged<bool> onChanged;

  const _TransactionTypeTabs({required this.isIncome, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Expense'),
              selected: !isIncome,
              onSelected: (_) => onChanged(false),
              selectedColor: AppColors.danger.withValues(alpha: 0.15),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: !isIncome ? AppColors.danger : null,
              ),
            ),
          ),
        ),
        Expanded(
          child: ChoiceChip(
            label: const Text('Income'),
            selected: isIncome,
            onSelected: (_) => onChanged(true),
            selectedColor: AppColors.neon.withValues(alpha: 0.2),
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: isIncome ? AppColors.neon : null,
            ),
          ),
        ),
      ],
    );
  }
}
