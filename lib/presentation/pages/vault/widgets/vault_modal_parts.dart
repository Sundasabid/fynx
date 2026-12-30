import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/money/money.dart';

/// The grab handle at the top of the sheet.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      width: 40,
      height: 5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: isDark ? 0.3 : 0.2),
          borderRadius: BorderRadius.circular(2.5),
        ),
      ),
    );
  }
}

/// "DEPOSIT TO VAULT" over the vault's name.
class VaultModalHeader extends StatelessWidget {
  const VaultModalHeader({required this.name, required this.color, super.key});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        Text(
          'DEPOSIT TO VAULT',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            color: isDark ? color : color.withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          name,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: isDark ? Colors.white : AppColors.textOnLight,
          ),
        ),
      ],
    );
  }
}

/// What the vault still needs, or that it needs nothing.
class VaultRemainingNote extends StatelessWidget {
  const VaultRemainingNote({
    required this.remainingMinor,
    required this.symbol,
    required this.color,
    super.key,
  });

  final int remainingMinor;
  final String symbol;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (remainingMinor <= 0) {
      return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Icon(Icons.celebration_rounded, color: color, size: 18),
          Text(
            'VAULT FULLY FUNDED',
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    return Text(
      'Remaining needed: $symbol'
      '${Money.format(remainingMinor, showDecimals: false)}',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: isDark ? Colors.grey : AppColors.textOnLightMuted,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// The frosted sheet the funding controls sit in.
class VaultSheet extends StatelessWidget {
  const VaultSheet({required this.color, required this.child, super.key});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
      child: DecoratedBox(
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
        child: Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 12,
            bottom: MediaQuery.viewInsetsOf(context).bottom + 32,
          ),
          // Scrollable because at a large system font the sheet is taller
          // than the room a bottom sheet is given, and the deposit button is
          // the last thing in it.
          child: SingleChildScrollView(child: child),
        ),
      ),
    );
  }
}
