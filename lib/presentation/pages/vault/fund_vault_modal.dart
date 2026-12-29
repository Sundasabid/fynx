import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../domain/entities/vault.dart';
import '../../../core/widgets/penny_primary_button.dart';
import '../../bloc/vault/vault_bloc.dart';
import '../../bloc/vault/vault_event.dart';
import 'package:penny/core/money/money.dart';
import '../../../config/themes/app_colors.dart';

class FundVaultModal extends StatefulWidget {
  final VaultEntity vault;
  final String symbol;

  const FundVaultModal({super.key, required this.vault, required this.symbol});

  @override
  State<FundVaultModal> createState() => _FundVaultModalState();
}

class _FundVaultModalState extends State<FundVaultModal> {
  /// In minor units (paise). See [Money].
  late int _allocateValueMinor;

  /// The slider and the arrow buttons move in whole tens of the major
  /// unit, which is what someone transferring into a jar expects.
  static const int _stepMinor = 10 * Money.minorUnitsPerMajor;

  @override
  void initState() {
    super.initState();
    _allocateValueMinor = 0;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = _colorFromHex(widget.vault.colorHex);
    // Calculate remaining amount needed
    final remainingMinor =
        (widget.vault.targetAmountMinor - widget.vault.savedAmountMinor).clamp(
          0,
          Money.maxMinor,
        );

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.8)
              : Colors.white.withValues(alpha: 0.95),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
          border: Border.all(
            color: isDark
                ? color.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.05),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.1),
              blurRadius: 30,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.grey.withValues(alpha: 0.3)
                    : Colors.grey.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2.5),
              ),
            ),
            const SizedBox(height: 32),

            Text(
              'DEPOSIT TO VAULT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: isDark ? color : color.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.vault.name,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: isDark ? Colors.white : AppColors.textOnLight,
              ),
            ),

            const SizedBox(height: 40),

            // Slider value
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  widget.symbol,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? color.withValues(alpha: 0.7)
                        : color.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  Money.format(_allocateValueMinor, showDecimals: false),
                  style: TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w900,
                    color: color,
                    letterSpacing: -2,
                    shadows: [
                      if (!isDark)
                        Shadow(
                          color: color.withValues(alpha: 0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),

            // Slider with Arrows
            Row(
              children: [
                _buildArrowButton(
                  icon: Icons.remove_circle_outline_rounded,
                  label: 'Put in less',
                  color: color,
                  isEnabled: _allocateValueMinor > 0,
                  onPressed: () => setState(() {
                    var next = (_allocateValueMinor ~/ _stepMinor) * _stepMinor;
                    if (next == _allocateValueMinor) next -= _stepMinor;
                    _allocateValueMinor = next.clamp(0, remainingMinor);
                  }),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: color,
                      inactiveTrackColor: color.withValues(
                        alpha: isDark ? 0.1 : 0.15,
                      ),
                      thumbColor: Colors.white,
                      overlayColor: color.withValues(alpha: 0.1),
                      trackHeight: 12,
                      thumbShape: RoundSliderThumbShape(
                        enabledThumbRadius: 16,
                        elevation: isDark ? 6 : 4,
                        pressedElevation: 10,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 30,
                      ),
                    ),
                    // Slider speaks in doubles, so the major-unit figure is
                    // what it is given and what comes back is converted.
                    child: Slider(
                      value: _allocateValueMinor.asMajorDouble,
                      min: 0,
                      max: remainingMinor > 0
                          ? remainingMinor.asMajorDouble
                          : 100,
                      divisions: remainingMinor > _stepMinor
                          ? (remainingMinor ~/ _stepMinor).clamp(1, 100)
                          : 10,
                      onChanged: remainingMinor > 0
                          ? (val) => setState(
                              () => _allocateValueMinor = Money.fromMajor(val),
                            )
                          : null,
                    ),
                  ),
                ),
                _buildArrowButton(
                  icon: Icons.add_circle_outline_rounded,
                  label: 'Put in more',
                  color: color,
                  isEnabled: _allocateValueMinor < remainingMinor,
                  onPressed: () => setState(() {
                    var next =
                        ((_allocateValueMinor + _stepMinor - 1) ~/ _stepMinor) *
                        _stepMinor;
                    if (next == _allocateValueMinor) next += _stepMinor;
                    _allocateValueMinor = next.clamp(0, remainingMinor);
                  }),
                ),
              ],
            ),

            const SizedBox(height: 16),
            remainingMinor > 0
                ? Text(
                    'Remaining needed: ${widget.symbol}'
                    '${Money.format(remainingMinor, showDecimals: false)}',
                    style: TextStyle(
                      color: isDark ? Colors.grey : AppColors.textOnLightMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.celebration_rounded, color: color, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        'VAULT FULLY FUNDED',
                        style: TextStyle(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),

            const SizedBox(height: 48),

            PennyPrimaryButton(
              text: 'TRANSFER FUNDS',
              onPressed: _allocateValueMinor > 0
                  ? () {
                      final updated = widget.vault.copyWith(
                        savedAmountMinor:
                            widget.vault.savedAmountMinor + _allocateValueMinor,
                      );
                      context.read<VaultBloc>().add(
                        UpdateVaultRequested(updated),
                      );
                      Navigator.pop(context);
                    }
                  : null,
            ),

            const SizedBox(height: 24),

            // Quick Withdraw Button
            if (widget.vault.savedAmountMinor > 0)
              TextButton(
                onPressed: () {
                  _showWithdrawConfirm(context, color);
                },
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                child: const Text(
                  'Empty Vault (Withdraw All)',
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

  Widget _buildArrowButton({
    required IconData icon,
    required String label,
    required Color color,
    required bool isEnabled,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: label,
      onPressed: isEnabled ? onPressed : null,
      icon: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isEnabled ? color.withValues(alpha: 0.1) : Colors.transparent,
        ),
        child: Icon(
          icon,
          color: isEnabled ? color : Colors.grey.withValues(alpha: 0.3),
          size: 32,
        ),
      ),
    );
  }

  void _showWithdrawConfirm(BuildContext context, Color color) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectanglePlatform.borderRadius32,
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
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'CANCEL',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () {
              final updated = widget.vault.copyWith(savedAmountMinor: 0);
              context.read<VaultBloc>().add(UpdateVaultRequested(updated));
              Navigator.pop(ctx); // Close dialog
              Navigator.pop(context); // Close modal
            },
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
  }

  Color _colorFromHex(String hex) {
    if (hex.isEmpty) return Colors.blue;
    final buffer = StringBuffer();
    if (hex.length == 6 || hex.length == 7) buffer.write('ff');
    buffer.write(hex.replaceFirst('#', ''));
    try {
      return Color(int.parse(buffer.toString(), radix: 16));
    } catch (_) {
      return Colors.blue;
    }
  }
}

class RoundedRectanglePlatform {
  static final borderRadius32 = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(32),
  );
}
