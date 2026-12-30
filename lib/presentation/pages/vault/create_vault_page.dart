// Audit reference: AUDIT_REPORT.md — H31 (a form that created a second vault
// on a second tap and closed before it knew the first had been saved), M9
// (320-line file) and H8 (no widget test).

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../core/money/money.dart';
import '../../../core/utils/hex_color.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/vault.dart';
import '../../bloc/vault/vault_bloc.dart';
import '../../bloc/vault/vault_event.dart';
import '../../bloc/vault/vault_state.dart';
import 'widgets/construct_vault_button.dart';
import 'widgets/vault_colour_picker.dart';
import 'widgets/vault_form_fields.dart';

/// Creates a savings vault: a goal amount, a name and a colour.
class CreateVaultPage extends StatefulWidget {
  const CreateVaultPage({super.key});

  @override
  State<CreateVaultPage> createState() => _CreateVaultPageState();
}

class _CreateVaultPageState extends State<CreateVaultPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  String _colorHex = VaultColourPicker.defaultHex;

  /// True from the dispatch until the write lands or fails.
  ///
  /// Each attempt used to mint a fresh UUID and pop on the next line, so two
  /// taps made two vaults and a refused save made none while looking exactly
  /// like a successful one (audit H31).
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amountMinor = Money.tryParse(_amountCtrl.text);
    if (amountMinor == null) return;

    setState(() => _saving = true);
    context.read<VaultBloc>().add(
      AddVaultRequested(
        VaultEntity(
          id: const Uuid().v4(),
          name: _nameCtrl.text.trim(),
          targetAmountMinor: amountMinor,
          savedAmountMinor: 0,
          colorHex: _colorHex,
          iconName: 'savings',
          createdAt: DateTime.now(),
        ),
      ),
    );
  }

  void _onVaultState(BuildContext context, VaultState state) {
    if (!_saving) return;

    if (state.actionSuccess) {
      Navigator.of(context).pop();
      return;
    }

    final message = state.errorMessage;
    if (message != null) {
      setState(() => _saving = false);
      AppToast.error(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = colorFromHex(_colorHex);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const PennyBackButton(),
        centerTitle: true,
        title: Text(
          'NEW VAULT',
          style: TextStyle(
            letterSpacing: 2,
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: (isDark ? Colors.white : Colors.black).withValues(
              alpha: 0.6,
            ),
          ),
        ),
      ),
      body: BlocListener<VaultBloc, VaultState>(
        listenWhen: (previous, current) =>
            previous.actionSuccess != current.actionSuccess ||
            previous.failure != current.failure,
        listener: _onVaultState,
        child: Stack(
          children: [
            _AmbientGlow(color: color),
            SafeArea(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: VaultFieldLabel('GOAL AMOUNT')),
                      const SizedBox(height: 8),
                      VaultGoalAmountField(
                        controller: _amountCtrl,
                        color: color,
                      ),
                      const SizedBox(height: 48),
                      _DetailsCard(
                        nameController: _nameCtrl,
                        colorHex: _colorHex,
                        onColourSelected: (hex) =>
                            setState(() => _colorHex = hex),
                      ),
                      const SizedBox(height: 48),
                      ConstructVaultButton(
                        color: color,
                        saving: _saving,
                        onPressed: _submit,
                      ),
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

/// The name and colour of the vault, in one frosted card.
class _DetailsCard extends StatelessWidget {
  const _DetailsCard({
    required this.nameController,
    required this.colorHex,
    required this.onColourSelected,
  });

  final TextEditingController nameController;
  final String colorHex;
  final ValueChanged<String> onColourSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardColor.withValues(alpha: isDark ? 0.4 : 1.0),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const VaultFieldLabel('VAULT NAME'),
          VaultNameField(controller: nameController),
          Divider(color: theme.dividerColor.withValues(alpha: 0.1)),
          const SizedBox(height: 16),
          const VaultFieldLabel('VAULT COLOR'),
          const SizedBox(height: 16),
          VaultColourPicker(
            selectedHex: colorHex,
            onSelected: onColourSelected,
          ),
        ],
      ),
    );
  }
}

/// The wash of the chosen colour behind the top-left corner.
///
/// The screen used to lay a full-screen `BackdropFilter` at sigma 40 over
/// everything to soften this one circle, which re-blurred the whole page on
/// every keystroke. Blurring the circle alone, inside a RepaintBoundary, is
/// the same picture for a fraction of the work (CLAUDE.md §1).
class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: -50,
      left: -50,
      child: RepaintBoundary(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.15),
            ),
          ),
        ),
      ),
    );
  }
}
