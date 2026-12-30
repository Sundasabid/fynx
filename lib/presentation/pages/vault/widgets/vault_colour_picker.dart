import 'package:flutter/material.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/hex_color.dart';

/// One vault colour, with the name a screen reader needs.
typedef VaultColour = ({String name, String hex});

/// The row of colours a new vault can be given.
///
/// Each swatch is announced as a named choice in a group — "Cyan, selected" —
/// instead of being a [GestureDetector] that said nothing at all: colour on
/// its own cannot carry the meaning (CLAUDE.md §11, audit H31).
class VaultColourPicker extends StatelessWidget {
  const VaultColourPicker({
    required this.selectedHex,
    required this.onSelected,
    super.key,
  });

  /// The six the app offers. Static, so the list is not rebuilt with the
  /// screen.
  static const List<VaultColour> colours = [
    (name: 'Cyan', hex: '#00E5FF'),
    (name: 'Magenta', hex: '#FF00FF'),
    (name: 'Green', hex: '#00FF88'),
    (name: 'Gold', hex: '#FFD700'),
    (name: 'Coral', hex: '#FF3366'),
    (name: 'Purple', hex: '#8A2BE2'),
  ];

  static const String defaultHex = '#00E5FF';

  final String selectedHex;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (final colour in colours)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.lg),
              child: _Swatch(
                colour: colour,
                selected: colour.hex == selectedHex,
                onTap: () => onSelected(colour.hex),
              ),
            ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.colour,
    required this.selected,
    required this.onTap,
  });

  final VaultColour colour;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(colour.hex);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: colour.name,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: selected ? 0.2 : 0.1),
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? color : Colors.transparent,
                width: 2,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.4),
                        blurRadius: 10,
                      ),
                    ]
                  : const [],
            ),
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
