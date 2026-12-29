import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../config/themes/app_dimens.dart';

/// Two grey bars where a line of model-written text will go.
///
/// A skeleton rather than a spinner, because the text it stands in for is a
/// nice-to-have on top of insights that are already on screen: a spinner
/// here would suggest the screen itself was still loading.
class NoteShimmer extends StatelessWidget {
  const NoteShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Shimmer.fromColors(
      baseColor: isDark ? Colors.white10 : Colors.black12,
      highlightColor: isDark ? Colors.white24 : Colors.black26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 14,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            height: 14,
            width: 200,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}
