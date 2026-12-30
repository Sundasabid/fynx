import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import 'voice_stage.dart';

/// The one control on the screen: tap to record, tap again to stop.
///
/// Was a [GestureDetector] around a decorated circle — an icon with no label
/// at all, so a screen reader was told neither that it was a button nor
/// whether it would start or stop (audit H20). Its pulse also ran for the
/// life of the screen, rebuilding sixty times a second to apply a scale of
/// 1.0 while idle, and kept running when the system had asked for no
/// animation.
class RecordButton extends StatefulWidget {
  const RecordButton({required this.stage, required this.onTap, super.key});

  final VoiceStage stage;
  final VoidCallback onTap;

  @override
  State<RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<RecordButton>
    with TickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  // The outward "radar ping" rings.
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  bool _motionAllowed = true;

  bool get _isRecording => widget.stage == VoiceStage.recording;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionAllowed = !MediaQuery.disableAnimationsOf(context);
    _syncAnimations();
  }

  @override
  void didUpdateWidget(RecordButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stage != widget.stage) _syncAnimations();
  }

  /// Runs only while recording, and only if the system allows motion.
  void _syncAnimations() {
    if (_isRecording && _motionAllowed) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
      if (!_ripple.isAnimating) _ripple.repeat();
    } else {
      _pulse.stop();
      _ripple.stop();
      _pulse.value = 0;
      _ripple.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.stage == VoiceStage.processing) {
      return const SizedBox.square(
        dimension: 96,
        child: CircularProgressIndicator(color: AppColors.neon, strokeWidth: 3),
      );
    }

    final color = _isRecording ? AppColors.danger : AppColors.neon;

    return Semantics(
      button: true,
      label: _isRecording ? 'Stop recording' : 'Start recording',
      child: InkResponse(
        onTap: widget.onTap,
        radius: 90,
        containedInkWell: false,
        child: SizedBox.square(
          dimension: 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_isRecording)
                RepaintBoundary(
                  child: _Ripples(ripple: _ripple, color: color),
                ),
              RepaintBoundary(
                child: _Dial(
                  pulse: _pulse,
                  color: color,
                  isRecording: _isRecording,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ripples extends StatelessWidget {
  const _Ripples({required this.ripple, required this.color});

  final Animation<double> ripple;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ripple,
      builder: (context, child) => Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            _Ring(t: (ripple.value + i / 3) % 1.0, color: color),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.t, required this.color});

  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: (1.0 - t) * 0.5,
      child: Container(
        width: 112 + (68 * t),
        height: 112 + (68 * t),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2),
        ),
      ),
    );
  }
}

class _Dial extends StatelessWidget {
  const _Dial({
    required this.pulse,
    required this.color,
    required this.isRecording,
  });

  final Animation<double> pulse;
  final Color color;
  final bool isRecording;

  @override
  Widget build(BuildContext context) {
    final dial = Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.15),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isRecording ? 0.3 : 0.2),
            blurRadius: isRecording ? 34 : 24,
            spreadRadius: isRecording ? 4 : 2,
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          child: Icon(
            isRecording ? Icons.stop_rounded : Icons.mic_rounded,
            size: 34,
            color: Colors.white,
          ),
        ),
      ),
    );

    if (!isRecording) return dial;

    return AnimatedBuilder(
      animation: pulse,
      builder: (context, child) =>
          Transform.scale(scale: 1.0 + (pulse.value * 0.1), child: child),
      child: dial,
    );
  }
}
