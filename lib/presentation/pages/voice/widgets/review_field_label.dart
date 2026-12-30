import 'package:flutter/material.dart';

/// The small caption above a field on the confirm screen.
class ReviewFieldLabel extends StatelessWidget {
  const ReviewFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
