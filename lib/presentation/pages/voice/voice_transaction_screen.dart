import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../../app/di.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/error/result.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../data/datasources/voice_remote_data_source.dart';
import '../../../data/services/voice_extraction_service.dart';
import 'package:go_router/go_router.dart';

enum _VoiceStage { idle, recording, processing, error }

class VoiceTransactionScreen extends StatefulWidget {
  const VoiceTransactionScreen({super.key});

  @override
  State<VoiceTransactionScreen> createState() => _VoiceTransactionScreenState();
}

class _VoiceTransactionScreenState extends State<VoiceTransactionScreen>
    with TickerProviderStateMixin {
  final _recorder = AudioRecorder();
  final _extractionService = VoiceExtractionService(
    VoiceRemoteDataSource(di<ApiClient>()),
  );

  _VoiceStage _stage = _VoiceStage.idle;
  String? _errorMessage;
  Timer? _timer;
  int _secondsElapsed = 0;
  String _pendingMimeType = 'audio/aac';
  static const int _maxSeconds =
      120; // 2 min max, keeps well under upload limits

  late final AnimationController _pulseController;
  // Drives the outward-expanding "radar ping" rings around the mic button.
  late final AnimationController _rippleController;
  // Drives the blinking red REC dot next to the timer.
  late final AnimationController _blinkController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    _rippleController.dispose();
    _blinkController.dispose();
    _recorder.dispose();
    super.dispose();
  }

  /// The mic button is a single toggle: tap once to start, tap again (same
  /// button) to stop and begin extraction.
  void _handleMicTap() {
    switch (_stage) {
      case _VoiceStage.idle:
      case _VoiceStage.error:
        _startRecording();
        break;
      case _VoiceStage.recording:
        _stopRecording();
        break;
      case _VoiceStage.processing:
        break; // no-op while extracting
    }
  }

  Future<void> _startRecording() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      if (!mounted) return;
      AppToast.warning(context, 'Microphone permission is needed to record.');
      return;
    }

    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/txn_${DateTime.now().millisecondsSinceEpoch}.m4a';

    var mimeType = 'audio/aac';
    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: path,
      );
    } catch (_) {
      // Fallback for platforms without AAC support (e.g. some web browsers).
      mimeType = 'audio/ogg';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.opus,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: path,
      );
    }

    if (!mounted) return;
    setState(() {
      _stage = _VoiceStage.recording;
      _secondsElapsed = 0;
      _pendingMimeType = mimeType;
    });
    _rippleController.repeat();
    _blinkController.repeat(reverse: true);

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _secondsElapsed++);
      if (_secondsElapsed >= _maxSeconds) _stopRecording();
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    _rippleController.stop();
    _blinkController.stop();
    final path = await _recorder.stop();
    if (!mounted) return;
    setState(() => _stage = _VoiceStage.processing);

    if (path == null) {
      setState(() {
        _stage = _VoiceStage.error;
        _errorMessage = "Recording didn't save. Please try again.";
      });
      return;
    }

    await _processRecording(path, _pendingMimeType);
  }

  Future<void> _processRecording(String path, String mimeType) async {
    try {
      final bytes = await File(path).readAsBytes();
      final result = await _extractionService.extractFromAudio(
        audioBytes: bytes,
        mimeType: mimeType,
      );

      if (!mounted) return;

      switch (result) {
        case Ok(:final value):
          // The extracted draft has nowhere to live but memory, so it goes
          // as `extra` rather than in the path.
          context.pushReplacement('/voice-review', extra: value);
        case Err(:final failure):
          setState(() {
            _stage = _VoiceStage.error;
            // The app's own wording, never the server's: a 500's body names
            // models and routes (never-ignore rule 11).
            _errorMessage = failure.userMessage;
          });
      }
    } finally {
      // The recording is the person's own voice and has served its purpose.
      // It is not kept, whether the call worked or not.
      await _deleteRecording(path);
    }
  }

  /// Removes the temporary recording from disk.
  ///
  /// A failure here is not worth telling anyone about — the OS clears its own
  /// temp directory eventually — but leaving voice notes of someone's
  /// finances lying around is worth the attempt (CLAUDE.md §4).
  Future<void> _deleteRecording(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (error) {
      AppLogger.error('voice', 'could not delete the recording', error);
    }
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Voice Entry'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // Hints stay visible through recording too — they shouldn't
              // disappear the moment you start, since that's exactly when
              // you need them most.
              if (_stage == _VoiceStage.idle || _stage == _VoiceStage.recording)
                _buildInstructions(theme, isDark),
              const SizedBox(height: 40),
              if (_stage != _VoiceStage.error) ...[
                _buildMicButton(theme, isDark),
                const SizedBox(height: 20),
              ],
              _buildStatusText(theme, isDark),
              const SizedBox(height: 40),
              if (_stage == _VoiceStage.error) _buildErrorActions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInstructions(ThemeData theme, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface2,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Record your transaction',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Mention these details clearly:',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          _instructionLine('Amount — e.g. "two thousand rupees"'),
          _instructionLine('Who you paid or received from — e.g. "to Karim"'),
          _instructionLine('Category — food, transport, bills, shopping, etc.'),
          _instructionLine('Payment method — cash, Easypaisa, card'),
        ],
      ),
    );
  }

  Widget _instructionLine(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  '),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  /// The single record/stop toggle. Idle = static neon ring, tap to start.
  /// Recording = pulsing red ring with outward radar-style ripples, tap the
  /// same spot to stop and extract.
  Widget _buildMicButton(ThemeData theme, bool isDark) {
    if (_stage == _VoiceStage.processing) {
      return const SizedBox(
        width: 96,
        height: 96,
        child: CircularProgressIndicator(color: AppColors.neon, strokeWidth: 3),
      );
    }

    final isRecording = _stage == _VoiceStage.recording;
    final color = isRecording ? AppColors.danger : AppColors.neon;

    return GestureDetector(
      onTap: _handleMicTap,
      child: SizedBox(
        width: 180,
        height: 180,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (isRecording)
              AnimatedBuilder(
                animation: _rippleController,
                builder: (context, child) {
                  return Stack(
                    alignment: Alignment.center,
                    children: List.generate(3, (i) {
                      final t = (_rippleController.value + i / 3) % 1.0;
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
                    }),
                  );
                },
              ),
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = isRecording
                    ? 1.0 + (_pulseController.value * 0.1)
                    : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: 0.15),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(
                            alpha: isRecording ? 0.3 : 0.2,
                          ),
                          blurRadius: isRecording ? 34 : 24,
                          spreadRadius: isRecording ? 4 : 2,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                        ),
                        child: Icon(
                          isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                          size: 34,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusText(ThemeData theme, bool isDark) {
    final mutedColor = isDark
        ? AppColors.textOnDarkMuted
        : AppColors.textOnLightMuted;

    switch (_stage) {
      case _VoiceStage.idle:
        return Text(
          'Tap to start recording',
          style: theme.textTheme.bodyMedium?.copyWith(color: mutedColor),
        );
      case _VoiceStage.recording:
        return Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _blinkController,
                  builder: (context, child) => Opacity(
                    opacity: 0.3 + (_blinkController.value * 0.7),
                    child: child,
                  ),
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
                Text(
                  _formatDuration(_secondsElapsed),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Tap to stop',
              style: theme.textTheme.bodyMedium?.copyWith(color: mutedColor),
            ),
          ],
        );
      case _VoiceStage.processing:
        return Text(
          'Extracting transaction details…',
          style: theme.textTheme.bodyMedium?.copyWith(color: mutedColor),
        );
      case _VoiceStage.error:
        return Column(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: AppColors.danger,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        );
    }
  }

  Widget _buildErrorActions() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: () => setState(() => _stage = _VoiceStage.idle),
            child: const Text(
              'Try Again',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Add Manually Instead'),
        ),
      ],
    );
  }
}
