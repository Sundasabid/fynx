import 'package:flutter/material.dart';

/// Keeps the app a readable column on a wide screen (audit M13).
///
/// Fynx is a single-column phone layout. Run unchanged on an 834-pixel tablet
/// it does not break, it just stops reading: a transaction row stretches a
/// forearm's width, a figure sits alone at the far right of an empty line, and
/// a form field is wider than any name anyone will type into it.
///
/// This bounds it instead. On a phone — anything at or under [maxWidth] — it
/// is a no-op, which is why it can sit over the whole app at no risk. Beyond
/// that it centres the column and paints the margins in the scaffold's own
/// colour, so the result reads as a choice rather than as a window someone
/// forgot to resize.
///
/// A phone layout centred on a tablet is a deliberately modest answer. A
/// list-and-detail layout that uses the width properly is a different app, not
/// a wrapper, and is worth building only once a tablet is a platform Fynx
/// supports rather than one it merely runs on.
class BoundedContent extends StatelessWidget {
  const BoundedContent({required this.child, this.maxWidth = 600, super.key});

  final Widget child;

  /// The widest the content is allowed to be, in logical pixels.
  ///
  /// 600 is where Material stops calling a window compact, and about where a
  /// line of text stops being comfortable to read.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    // `sizeOf` rather than `MediaQuery.of`: this depends on the width alone,
    // and `of` would rebuild the whole app every time the keyboard changed
    // the view insets (CLAUDE.md §1).
    final width = MediaQuery.sizeOf(context).width;
    if (width <= maxWidth) return child;

    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}
