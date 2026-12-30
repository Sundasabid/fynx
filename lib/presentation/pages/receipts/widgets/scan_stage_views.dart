import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import 'scan_action_button.dart';

/// Nothing picked yet.
class ScanIdleView extends StatelessWidget {
  const ScanIdleView({required this.onScan, super.key});

  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      key: const ValueKey('idle'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.document_scanner_rounded,
              size: 100,
              color: scheme.onSurface.withValues(alpha: 0.05),
            ),
            const SizedBox(height: 48),
            ScanActionButton(
              label: 'SNAP RECEIPT',
              icon: Icons.camera_alt_rounded,
              onPressed: onScan,
              isPrimary: true,
            ),
            const SizedBox(height: 16),
            Text(
              'Printed or handwritten',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The photo is being stored and read.
class ScanProcessingView extends StatefulWidget {
  const ScanProcessingView({super.key});

  @override
  State<ScanProcessingView> createState() => _ScanProcessingViewState();
}

class _ScanProcessingViewState extends State<ScanProcessingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A repeating animation never settles, so it must not run when the system
    // has asked for no animation — and it lives here, with the stage it
    // belongs to, rather than on the page. On the page it was started in
    // initState and kept pulsing through the idle, review and error stages
    // too: a frame every vsync for a glow nobody was looking at.
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('processing'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Only the glow repaints, not the labels beneath it.
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, child) => Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.neon.withValues(
                        alpha: 0.2 + (0.3 * _pulse.value),
                      ),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.neon.withValues(
                          alpha: 0.15 * _pulse.value,
                        ),
                        blurRadius: 40,
                        spreadRadius: 10,
                      ),
                    ],
                  ),
                  child: child,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.neon,
                  size: 48,
                ),
              ),
            ),
            const SizedBox(height: 32),
            // One spoken announcement for the whole stage, so a screen reader
            // says what is happening rather than reading a decorative glow.
            Semantics(
              liveRegion: true,
              label: 'Reading the receipt',
              child: const Text(
                'FYNX IS READING...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  letterSpacing: 2,
                  color: AppColors.neon,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Scanning handwriting and structure',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pick, the upload or the reading failed.
class ScanErrorView extends StatelessWidget {
  const ScanErrorView({
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      key: const ValueKey('error'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, color: scheme.error, size: 64),
            const SizedBox(height: 24),
            Text(
              'OOPS!',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            Text(
              message ?? 'Something went wrong while reading the receipt.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 32),
            ScanActionButton(
              label: 'TRY AGAIN',
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
              isPrimary: true,
            ),
          ],
        ),
      ),
    );
  }
}
