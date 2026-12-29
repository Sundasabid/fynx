import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// The raised panel an auth form sits in.
class AuthCard extends StatelessWidget {
  const AuthCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: child,
    );
  }
}
