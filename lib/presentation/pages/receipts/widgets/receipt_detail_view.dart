import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../domain/entities/receipt.dart';
import '../../../bloc/receipt/receipt_bloc.dart';
import '../../../bloc/receipt/receipt_event.dart';
import '../../../widgets/receipts/receipt_photo.dart';
import '../../../widgets/account_currency.dart';

/// One stored receipt: its photo, what it was for, and what it cost.
class ReceiptDetailView extends StatelessWidget {
  const ReceiptDetailView({required this.receipt, super.key});

  final ReceiptEntity receipt;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'RECEIPT DETAIL',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 14,
            letterSpacing: 2,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Delete this receipt',
            icon: const Icon(Icons.delete_outline_rounded),
            color: Theme.of(context).colorScheme.error,
            onPressed: () => _confirmDelete(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Photo(imageReference: receipt.imagePath),
            const SizedBox(height: 32),
            _Headline(receipt: receipt),
            const SizedBox(height: 40),
            _DetailRow(
              label: 'CATEGORY',
              value: receipt.category,
              icon: Icons.category_rounded,
            ),
            const SizedBox(height: 16),
            // There used to be two more rows here, "PAYMENT METHOD: CASH" and
            // "SOURCE: SMART SCAN", both written into the widget. A receipt
            // carries neither field, so the first was a made-up fact about
            // someone's own money: a card payment was shown as cash. Only what
            // the receipt actually says is shown.
            _DetailRow(
              label: 'LOGGED FROM',
              value: 'Receipt scan',
              icon: Icons.auto_awesome_rounded,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Delete receipt?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'This removes the photo, deletes the transaction from your history '
          'and restores your budget balance.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text(
              'DELETE',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    context.read<ReceiptBloc>().add(DeleteReceiptRequested(receipt));
    Navigator.of(context).pop();
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.imageReference});

  final String imageReference;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      // sizeOf rather than MediaQuery.of: this depends on the size alone, so
      // it is not rebuilt when the keyboard or the text scale changes.
      height: MediaQuery.sizeOf(context).height * 0.5,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: ReceiptPhoto(imageReference: imageReference),
      ),
    );
  }
}

/// Who was paid, when, and how much.
class _Headline extends StatelessWidget {
  const _Headline({required this.receipt});

  final ReceiptEntity receipt;

  @override
  Widget build(BuildContext context) {
    final when = receipt.dateTime.toLocal();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.4);

    // A Wrap, not a Row: at a large system font a long merchant name and the
    // amount beside it are wider than a small phone (CLAUDE.md §11).
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                receipt.merchantName.toUpperCase(),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_month_rounded, size: 14, color: muted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      // UTC on the wire, local only for display
                      // (CLAUDE.md §5).
                      '${DateFormat('EEE, MMM d, yyyy').format(when)} • '
                      '${DateFormat('h:mm a').format(when)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.neon.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'AMOUNT',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  color: AppColors.neon,
                ),
              ),
              Text(
                // This screen said `Rs.` and the gallery said `PKR` for
                // the one figure, and neither asked the account what
                // currency it keeps its money in (audit H18).
                context.money(receipt.amountMinor),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: AppColors.neon,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.3);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: muted),
          const SizedBox(width: 16),
          // Expanded, because a long category used to overflow this row.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.toUpperCase(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
