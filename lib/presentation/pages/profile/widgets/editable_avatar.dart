import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/theme_surfaces.dart';

/// The profile photo, with the ring that breathes around it.
///
/// The glow used to be started with `repeat(reverse: true)` in `initState`
/// and never stopped: an animation running for as long as the screen was
/// open, through a system-wide "remove animations" setting and into the
/// background (CLAUDE.md §1, audit M9).
class EditableAvatar extends StatefulWidget {
  const EditableAvatar({
    super.key,
    this.photoUrl,
    this.displayName,
    this.onChangePhoto,
  });

  final String? photoUrl;
  final String? displayName;

  /// Null while there is no photo picker: the badge then says so when it is
  /// tapped rather than doing nothing, which is what the old
  /// `GestureDetector(onTap: () { /* TODO */ })` did.
  final VoidCallback? onChangePhoto;

  /// Up to two initials, for an account with no photo.
  static String initialsOf(String? name) {
    final parts = (name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }

  @override
  State<EditableAvatar> createState() => _EditableAvatarState();
}

class _EditableAvatarState extends State<EditableAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  bool _photoFailed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respects "Remove animations" / "Reduce Motion", and stops when the
    // setting is turned on while the screen is open.
    if (MediaQuery.disableAnimationsOf(context)) {
      _glow.stop();
      _glow.value = 0;
    } else if (!_glow.isAnimating) {
      _glow.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(EditableAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl) _photoFailed = false;
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final url = widget.photoUrl;
    final showPhoto = url != null && url.isNotEmpty && !_photoFailed;

    return Stack(
      alignment: Alignment.center,
      children: [
        // Only this ring rebuilds with the animation, not the avatar or the
        // badge beside it.
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _glow,
            builder: (context, _) => Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.neon.withValues(
                      alpha: 0.2 + (_glow.value * 0.2),
                    ),
                    blurRadius: 20 + (_glow.value * 20),
                    spreadRadius: 2 + (_glow.value * 4),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.neon.withValues(alpha: 0.3),
              width: 2,
            ),
          ),
          child: CircleAvatar(
            radius: 60,
            backgroundColor: isDark ? AppColors.darkCard : Colors.grey[200],
            // Decoded at the size it is drawn at, not at whatever the server
            // stored: a 2000-px photo in a 120-px circle is the same picture
            // and about 250 times the memory (CLAUDE.md §1).
            backgroundImage: showPhoto
                ? ResizeImage(
                    NetworkImage(url),
                    width: (120 * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                  )
                : null,
            // A dead photo URL used to throw an unhandled image exception.
            // Now it falls back to the initials.
            onBackgroundImageError: showPhoto
                ? (_, _) {
                    if (mounted) setState(() => _photoFailed = true);
                  }
                : null,
            child: showPhoto
                ? null
                : Text(
                    EditableAvatar.initialsOf(widget.displayName),
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: AppColors.neon,
                    ),
                  ),
          ),
        ),
        Positioned(
          bottom: 5,
          right: 5,
          child: Material(
            color: AppColors.neon,
            shape: CircleBorder(
              side: BorderSide(color: theme.cardSurface, width: 3),
            ),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              // Was a GestureDetector around a Container: a 40-px target
              // that a screen reader announced as an image and that did
              // nothing at all when tapped (CLAUDE.md §11).
              tooltip: 'Change profile photo',
              onPressed: widget.onChangePhoto,
              iconSize: 20,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.camera_alt_rounded, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
