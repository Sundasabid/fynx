// Audit reference: AUDIT_REPORT.md — H24 (a sheet that moved money and closed
// before it knew whether the move had landed), M9 (371-line file) and H8 (no
// widget test).

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../core/money/money.dart';
import '../../../core/utils/hex_color.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_primary_button.dart';
import '../../../domain/entities/vault.dart';
import '../../bloc/vault/vault_bloc.dart';
import '../../bloc/vault/vault_event.dart';
import '../../bloc/vault/vault_state.dart';
import 'widgets/vault_deposit_amount.dart';
import 'widgets/vault_deposit_slider.dart';
import 'widgets/vault_modal_parts.dart';

/// Moves money into a vault, or empties one back to safe-to-spend.
class FundVaultModal extends StatefulWidget {
  const FundVaultModal({required this.vault, required this.symbol, super.key});

  final VaultEntity vault;
  final String symbol;

  @override
  State<FundVaultModal> createState() => _FundVaultModalState();
}

class _FundVaultModalState extends State<FundVaultModal> {
  /// In minor units (paise). See [Money].
  int _amountMinor = 0;

  /// True from the moment a write is dispatched until it lands or fails.
  bool _saving = false;

  int get _remainingMinor =>
      (widget.vault.targetAmountMinor - widget.vault.savedAmountMinor).clamp(
        0,
        Money.maxMinor,
      );

  void _deposit() {
    if (_amountMinor <= 0 || _saving) return;
    _write(
      widget.vault.copyWith(
        savedAmountMinor: widget.vault.savedAmountMinor + _amountMinor,
      ),
    );
  }

  void _withdrawAll() => _write(widget.vault.copyWith(savedAmountMinor: 0));

  void _write(VaultEntity updated) {
    setState(() => _saving = true);
    context.read<VaultBloc>().add(UpdateVaultRequested(updated));
  }

  Future<void> _confirmWithdraw(Color color) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(dialogContext).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        title: const Text(
          'Empty Vault?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(
          'This will transfer all ${widget.symbol}'
          '${Money.format(widget.vault.savedAmountMinor, showDecimals: false)} '
          'back to your safe-to-spend balance.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'CONFIRM',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    // The sheet stays open until the write lands. It used to close both the
    // dialog and itself on the same line as the dispatch, so a withdrawal
    // the server refused looked exactly like one it accepted (audit H24).
    if (confirmed ?? false) _withdrawAll();
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(widget.vault.colorHex);
    final remainingMinor = _remainingMinor;

    return BlocListener<VaultBloc, VaultState>(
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
          setState(() => _saving = false);
          AppToast.error(context, message);
        }
      },
      child: VaultSheet(
        color: color,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            const SizedBox(height: 32),
            VaultModalHeader(name: widget.vault.name, color: color),
            const SizedBox(height: 40),
            VaultDepositAmount(
              amountMinor: _amountMinor,
              symbol: widget.symbol,
              color: color,
            ),
            const SizedBox(height: 32),
            VaultDepositSlider(
              amountMinor: _amountMinor,
              remainingMinor: remainingMinor,
              color: color,
              symbol: widget.symbol,
              onChanged: (value) => setState(() => _amountMinor = value),
            ),
            const SizedBox(height: 16),
            VaultRemainingNote(
              remainingMinor: remainingMinor,
              symbol: widget.symbol,
              color: color,
            ),
            const SizedBox(height: 48),
            PennyPrimaryButton(
              text: 'TRANSFER FUNDS',
              isLoading: _saving,
              onPressed: _amountMinor > 0 ? _deposit : null,
            ),
            const SizedBox(height: 24),
            if (widget.vault.savedAmountMinor > 0)
              TextButton(
                onPressed: _saving ? null : () => _confirmWithdraw(color),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  minimumSize: const Size(48, 48),
                ),
                child: const Text(
                  'Empty Vault (Withdraw All)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
