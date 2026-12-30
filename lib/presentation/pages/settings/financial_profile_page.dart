import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_icon_button.dart';
import 'package:penny/core/money/money.dart';
import '../../../config/themes/theme_surfaces.dart';
import '../../bloc/auth/auth_state.dart';
import 'widgets/confirm_dialogs.dart';

class FinancialProfilePage extends StatefulWidget {
  const FinancialProfilePage({super.key});

  @override
  State<FinancialProfilePage> createState() => _FinancialProfilePageState();
}

class _FinancialProfilePageState extends State<FinancialProfilePage> {
  final TextEditingController _incomeCtrl = TextEditingController();
  String _selectedCurrency = 'PKR';

  /// What the account had when the screen opened, to tell a real change
  /// from no change at all.
  String _savedCurrency = 'PKR';

  /// Set while the write is in flight, so Save cannot be tapped twice.
  bool _saving = false;

  /// Shown under the income field; null while the field is good.
  String? _incomeError;

  final List<String> _currencies = CurrencyHelper.getSupportedCurrencies();

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthBloc>().state.user;
    if (user.isNotEmpty) {
      final incomeMinor = user.monthlyIncomeMinor;
      _incomeCtrl.text = incomeMinor == null ? '' : Money.toInput(incomeMinor);
      _selectedCurrency = user.currency ?? 'PKR';
      _savedCurrency = _selectedCurrency;
    }
  }

  @override
  void dispose() {
    _incomeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;

    // An unreadable figure used to parse to null and be saved as "no
    // income at all", and the screen said it had been updated (audit H38).
    final typed = _incomeCtrl.text.trim();
    final incomeMinor = typed.isEmpty ? null : Money.tryParse(typed);
    if (typed.isNotEmpty && incomeMinor == null) {
      setState(() => _incomeError = 'Enter an amount like 50000 or 50000.50.');
      return;
    }
    setState(() => _incomeError = null);

    if (_selectedCurrency != _savedCurrency) {
      final agreed = await SettingsConfirmations.switchCurrency(
        context,
        code: _selectedCurrency,
        name: CurrencyHelper.getName(_selectedCurrency),
        symbol: CurrencyHelper.getSymbol(_selectedCurrency),
      );
      if (agreed != true || !mounted) return;
    }

    setState(() => _saving = true);
    context.read<AuthBloc>().add(
      AuthFinancialProfileUpdated(
        monthlyIncomeMinor: incomeMinor,
        currency: _selectedCurrency,
      ),
    );
  }

  /// Nothing is claimed about the save until the bloc reports on it.
  void _onAuthState(BuildContext context, AuthState state) {
    if (!_saving) return;

    if (state.status == AuthStatus.error) {
      setState(() => _saving = false);
      AppToast.error(
        context,
        state.errorMessage ?? 'That did not save. Please try again.',
      );
      return;
    }

    final user = state.user;
    final savedIncome = user.monthlyIncomeMinor;
    final typed = _incomeCtrl.text.trim();
    final wanted = typed.isEmpty ? null : Money.tryParse(typed);
    if (user.currency == _selectedCurrency && savedIncome == wanted) {
      setState(() => _saving = false);
      AppToast.success(context, 'Financial profile updated.');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        centerTitle: true,
        leading: const PennyBackButton(),
        title: Text(
          'Financial Profile',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      body: BlocListener<AuthBloc, AuthState>(
        listener: _onAuthState,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Set up your financial basics to help Fynx provide better insights and budgeting tools.",
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),

              Text(
                'Monthly Income',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _incomeCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: theme.fieldSurface,
                  hintText: 'e.g. 50000',
                  prefixIcon: const Icon(
                    Icons.monetization_on_rounded,
                    color: AppColors.neon,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: theme.dividerColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.neon),
                  ),
                  // Under the field it belongs to, not in a toast
                  // (CLAUDE.md §9).
                  errorText: _incomeError,
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Currency',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: theme.fieldSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCurrency,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.neon,
                    ),
                    items: _currencies
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(
                              '$c — ${CurrencyHelper.getName(c)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedCurrency = v);
                    },
                  ),
                ),
              ),

              const SizedBox(height: 48),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Save Changes',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
