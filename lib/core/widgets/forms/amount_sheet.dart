import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../money/money.dart';
import '../feedback/app_toast.dart';

/// Asks for an amount, and hands back minor units — or null if the user
/// backed out.
///
/// One sheet for what used to be two: Add Expense and Add Income each
/// carried their own 137-line copy, identical but for the word in the
/// heading, and each built a TextEditingController that nobody ever
/// disposed (CLAUDE.md never-ignore rule 12).
Future<int?> showAmountSheet(
  BuildContext context, {
  required int initialMinor,
  String title = 'Amount',
  String currencyCode = 'PKR',
}) {
  final theme = Theme.of(context);

  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: theme.scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) => _AmountSheet(
      initialMinor: initialMinor,
      title: title,
      currencyCode: currencyCode,
    ),
  );
}

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({
    required this.initialMinor,
    required this.title,
    required this.currencyCode,
  });

  final int initialMinor;
  final String title;
  final String currencyCode;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialMinor <= 0 ? '' : Money.toInput(widget.initialMinor),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _done() {
    // Refuses more than two decimal places rather than rounding the user's
    // own figure (see Money.tryParse).
    final parsed = Money.tryParse(_controller.text);
    if (parsed == null || parsed <= 0) {
      AppToast.warning(context, 'Enter a valid amount.');
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark
        ? AppColors.textOnDarkMuted
        : AppColors.textOnLightMuted;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        18 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : Colors.black.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Cancel',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.neon.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Text(
                  widget.currencyCode,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: muted,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _done(),
                    // Digits and one decimal point. It used to be
                    // digitsOnly, which forbade typing the paise the sheet
                    // claims to accept — and worse, the field was
                    // pre-filled with "500.00", so appending a digit let
                    // the formatter strip the point and turn five hundred
                    // rupees into five hundred thousand and five.
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.neon,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      filled: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _done,
              child: const Text(
                'Done',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
