import 'package:flutter/material.dart';

import '../../../../config/themes/theme_surfaces.dart';

/// What to say into the microphone.
///
/// Stays up while recording: that is exactly when it is needed.
class VoiceInstructions extends StatelessWidget {
  const VoiceInstructions({super.key});

  static const _lines = [
    'Amount — e.g. "two thousand"',
    'Who you paid or received from — e.g. "to Karim"',
    'Category — food, transport, bills, shopping, etc.',
    'Payment method — cash, Easypaisa, card',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Record your transaction',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Mention these details clearly:',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (final line in _lines) _InstructionLine(line),
        ],
      ),
    );
  }
}

class _InstructionLine extends StatelessWidget {
  const _InstructionLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  '),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
