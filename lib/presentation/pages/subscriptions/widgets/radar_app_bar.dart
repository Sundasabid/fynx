import 'package:flutter/material.dart';

import '../../../../core/widgets/penny_icon_button.dart';

/// The transparent bar over the Radar forms.
class RadarAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RadarAppBar({required this.title, super.key});

  final String title;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: const PennyBackButton(),
      title: Text(
        title,
        style: TextStyle(
          letterSpacing: 2,
          fontSize: 14,
          fontWeight: FontWeight.w900,
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.6),
        ),
      ),
      centerTitle: true,
    );
  }
}
