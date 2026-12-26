import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/error/result.dart';
import '../../../domain/repositories/forwarded_sms_repository.dart';
import '../../../domain/entities/forwarded_sms.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_state.dart';
import '../../bloc/forwarded_sms/forwarded_sms_bloc.dart';
import '../../bloc/forwarded_sms/forwarded_sms_event.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/utils/sms_forward_process_helper.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import 'package:penny/core/money/money.dart';

enum _SmsStage { paste, processing, review, error }

class AddSmsTransactionPage extends StatefulWidget {
  /// Pre-filled text, e.g. from the OS share sheet.
  final String? prefillText;

  const AddSmsTransactionPage({super.key, this.prefillText});

  @override
  State<AddSmsTransactionPage> createState() => _AddSmsTransactionPageState();
}

class _AddSmsTransactionPageState extends State<AddSmsTransactionPage> {
  _SmsStage _stage = _SmsStage.paste;
  String? _error;
  late final TextEditingController _rawTextController;

  final TextEditingController _merchantController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  String _selectedCategory = 'Others';
  bool _isIncome = false;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _rawTextController = TextEditingController(text: widget.prefillText ?? '');
  }

  @override
  void dispose() {
    _rawTextController.dispose();
    _merchantController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _parse() async {
    final rawText = _rawTextController.text.trim();
    if (rawText.isEmpty) return;

    setState(() {
      _stage = _SmsStage.processing;
      _error = null;
    });

    final repo = context.read<ForwardedSmsRepository>();
    final parsed = await repo.parseWithAI(rawText);

    if (!mounted) return;

    // The repository already turned any provider error into a Failure, so
    // the screen shows its short message and never the raw text (audit H2).
    if (parsed case Err(:final failure)) {
      _saveHistoryRecord(rawText, ForwardedSmsStatus.failed);
      setState(() {
        _stage = _SmsStage.error;
        _error = failure.userMessage;
      });
      return;
    }

    final data = parsed.valueOrNull;
    if (data == null) {
      _saveHistoryRecord(rawText, ForwardedSmsStatus.notTransaction);
      setState(() {
        _stage = _SmsStage.error;
        _error =
            "This message doesn't look like a transaction (it may be an OTP or marketing message).";
      });
      return;
    }

    _merchantController.text =
        (data['merchantName'] as String?) ?? 'Unknown Merchant';
    // The parser answers in major units, which is what the field shows.
    _amountController.text = Money.toInput(
      data['amount'] is num ? Money.fromMajor(data['amount'] as num) : 0,
    );
    _selectedCategory = (data['category'] as String?) ?? 'Others';
    _isIncome = data['isIncome'] == true;
    final dateStr = data['date'] as String?;
    _selectedDate = dateStr != null
        ? (DateTime.tryParse(dateStr) ?? DateTime.now())
        : DateTime.now();

    setState(() => _stage = _SmsStage.review);
  }

  void _saveHistoryRecord(String rawText, ForwardedSmsStatus status) {
    context.read<ForwardedSmsBloc>().add(
      SaveForwardedSmsRequested(
        ForwardedSmsEntity(
          id: const Uuid().v4(),
          rawText: rawText,
          status: status,
          dateTime: DateTime.now(),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  void _confirm() {
    final amountMinor = Money.tryParse(_amountController.text) ?? 0;
    if (amountMinor <= 0 || _merchantController.text.trim().isEmpty) {
      AppToast.warning(context, 'Amount and merchant name are required.');
      return;
    }

    SmsForwardProcessHelper.confirmAndSave(
      context,
      rawText: _rawTextController.text.trim(),
      merchantName: _merchantController.text.trim(),
      amountMinor: amountMinor,
      category: _selectedCategory,
      isIncome: _isIncome,
      dateTime: _selectedDate,
    );

    AppToast.success(context, 'Transaction saved!');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add via SMS')),
      body: SafeArea(
        child: Padding(padding: const EdgeInsets.all(16), child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    switch (_stage) {
      case _SmsStage.paste:
      case _SmsStage.processing:
      case _SmsStage.error:
        return _buildPasteView();
      case _SmsStage.review:
        return _buildReviewView();
    }
  }

  Widget _buildPasteView() {
    return ListView(
      children: [
        const Text(
          'Paste your bank/wallet SMS here — Fynx will read it automatically.',
          style: TextStyle(fontSize: 14),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _rawTextController,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'e.g. "HBL: Rs. 2,500 debited from account..."',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _stage == _SmsStage.processing ? null : _parse,
            child: _stage == _SmsStage.processing
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Parse Message'),
          ),
        ),
      ],
    );
  }

  Widget _buildReviewView() {
    return ListView(
      children: [
        const Text(
          'Confirm details:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _merchantController,
          decoration: const InputDecoration(
            labelText: 'Merchant / Payee',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Amount',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        BlocBuilder<CategoryBloc, CategoryState>(
          builder: (context, state) {
            final names = state.categories.map((c) => c.name).toSet().toList();
            if (!names.contains(_selectedCategory)) {
              names.add(_selectedCategory);
            }
            return DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: names
                  .map(
                    (name) => DropdownMenuItem(value: name, child: Text(name)),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _selectedCategory = value);
              },
            );
          },
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('Is this income (credit)?'),
          value: _isIncome,
          onChanged: (value) => setState(() => _isIncome = value),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Date'),
          subtitle: Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
          trailing: const Icon(Icons.calendar_today),
          onTap: _pickDate,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _stage = _SmsStage.paste),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _confirm,
                child: const Text('Confirm & Save'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
