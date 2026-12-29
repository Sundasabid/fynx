import 'package:flutter/material.dart';

import '../../../../core/widgets/feedback/app_toast.dart';

/// The "Google Account" button on Login and Sign Up.
///
/// Google Sign-In is not wired up yet, so the button says so rather than
/// failing silently. It stays in one place so that, when it is wired up, it
/// is wired up once.
class GoogleAuthButton extends StatelessWidget {
  const GoogleAuthButton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: OutlinedButton(
        onPressed: () => AppToast.info(context, 'Google Sign-In coming soon!'),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.g_mobiledata_rounded,
              size: 32,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            // Flexible, because at a large system font this label is wider
            // than a small phone's button (CLAUDE.md §11).
            Flexible(
              child: Text(
                'Google Account',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
