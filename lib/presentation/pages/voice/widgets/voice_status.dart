import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import 'voice_stage.dart';

/// What the screen is doing, in words, under the button.
class VoiceStatus extends StatelessWidget {
  const VoiceStatus({
    required this.stage,
    required this.secondsElapsed,
    required this.maxSeconds,
    required this.errorMessage,
    super.key,
  });

  final VoiceStage stage;
  final int secondsElapsed;
  final int maxSeconds;
  final String? errorMessage;

  static String formatDuration(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$rest';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.brightness == Brightness.dark
        ? AppColors.textOnDarkMuted
        : AppColors.textOnLightMuted;

    return switch (stage) {
      VoiceStage.idle => Text(
        'Tap to start recording',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(color: muted),
      ),
      VoiceStage.recording => _Recording(
        secondsElapsed: secondsElapsed,
        maxSeconds: maxSeconds,
        muted: muted,
      ),
      // A live region, so a screen reader says the wait has begun rather
      // than leaving the person on a silent screen.
      VoiceStage.processing => Semantics(
        liveRegion: true,
        child: Text(
          'Extracting transaction details…',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
      ),
      VoiceStage.error => _Failed(message: errorMessage),
    };
  }
}

class _Recording extends StatelessWidget {
  const _Recording({
    required this.secondsElapsed,
    required this.maxSeconds,
    required this.muted,
  });

  final int secondsElapsed;
  final int maxSeconds;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final left = maxSeconds - secondsElapsed;

    return Column(
      children: [
        Semantics(
          label:
              'Recording, '
              '${VoiceStatus.formatDuration(secondsElapsed)} so far',
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _RecDot(),
                Text(
                  VoiceStatus.formatDuration(secondsElapsed),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          // The recorder stops itself at the cap; the person used to find
          // that out only when it happened (audit H20).
          left <= 15 ? 'Tap to stop — $left seconds left' : 'Tap to stop',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
      ],
    );
  }
}

/// The blinking red dot beside the timer.
///
/// Its own widget with its own controller, so the blink repaints the dot
/// rather than the whole status block, and stops when the system asks for no
/// animation.
class _RecDot extends StatefulWidget {
  const _RecDot();

  @override
  State<_RecDot> createState() => _RecDotState();
}

class _RecDotState extends State<_RecDot> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _blink.stop();
      _blink.value = 1;
    } else if (!_blink.isAnimating) {
      _blink.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _blink,
        builder: (context, child) =>
            Opacity(opacity: 0.3 + (_blink.value * 0.7), child: child),
        child: Container(
          width: 10,
          height: 10,
          margin: const EdgeInsets.only(right: 8),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.danger,
          ),
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 40,
            color: AppColors.danger,
          ),
          const SizedBox(height: 12),
          Text(
            message ?? 'Something went wrong.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Try again, or go and type it.
class VoiceErrorActions extends StatelessWidget {
  const VoiceErrorActions({
    required this.onRetry,
    required this.onTypeInstead,
    super.key,
  });

  final VoidCallback onRetry;
  final VoidCallback onTypeInstead;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onRetry,
              child: const Text(
                'Try Again',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: onTypeInstead,
          child: const Text('Add Manually Instead'),
        ),
      ],
    );
  }
}
