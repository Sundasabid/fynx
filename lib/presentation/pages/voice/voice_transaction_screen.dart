import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../../app/di.dart';
import '../../../core/error/result.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../data/services/voice_extraction_service.dart';
import 'widgets/record_button.dart';
import 'widgets/voice_instructions.dart';
import 'widgets/voice_stage.dart';
import 'widgets/voice_status.dart';

/// Records a transaction by voice and sends it for extraction.
///
/// Nothing is written from a recording without the review screen: speech
/// recognition is wrong often enough, in more than one language here, that
/// writing straight from it would be putting guesses in someone's ledger.
class VoiceTransactionScreen extends StatefulWidget {
  const VoiceTransactionScreen({
    super.key,
    this.recorder,
    this.extraction,
    this.requestMicPermission,
    this.temporaryDirectory,
  });

  /// The four things this screen talks to outside itself.
  ///
  /// Injected so the recording flow can be tested at all: the microphone
  /// permission and the temporary directory are platform channels, and a
  /// widget test has neither (CLAUDE.md §12 — every state the screen can be
  /// in has to be checkable).
  final AudioRecorder? recorder;
  final VoiceExtractionService? extraction;
  final Future<bool> Function()? requestMicPermission;
  final Future<Directory> Function()? temporaryDirectory;

  @override
  State<VoiceTransactionScreen> createState() => _VoiceTransactionScreenState();
}

class _VoiceTransactionScreenState extends State<VoiceTransactionScreen> {
  late final AudioRecorder _recorder = widget.recorder ?? AudioRecorder();
  late final VoiceExtractionService _extraction =
      widget.extraction ?? di<VoiceExtractionService>();

  VoiceStage _stage = VoiceStage.idle;
  String? _errorMessage;
  Timer? _timer;
  int _secondsElapsed = 0;
  String _pendingMimeType = 'audio/aac';

  /// True from the first tap until the recorder is actually running.
  ///
  /// Asking for the microphone can sit on a system dialog for seconds, and
  /// the stage stays `idle` the whole time, so without this a second tap
  /// started a second recording and left the first `Timer.periodic` running
  /// for the life of the screen (CLAUDE.md §12 — the user taps twice).
  bool _starting = false;

  /// Two minutes, which keeps a recording well under the upload limit.
  static const int maxSeconds = 120;

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  /// The mic button is a single toggle: tap once to start, tap again to stop
  /// and begin extraction.
  void _handleMicTap() {
    switch (_stage) {
      case VoiceStage.idle:
      case VoiceStage.error:
        if (_starting) return;
        _startRecording();
      case VoiceStage.recording:
        _stopRecording();
      case VoiceStage.processing:
        break; // nothing to do while extracting
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _stage = VoiceStage.error;
      _errorMessage = message;
    });
  }

  Future<bool> _micAllowed() async {
    final ask = widget.requestMicPermission;
    if (ask != null) return ask();
    return (await Permission.microphone.request()).isGranted;
  }

  Future<void> _startRecording() async {
    _starting = true;
    try {
      await _start();
    } finally {
      _starting = false;
    }
  }

  Future<void> _start() async {
    final allowed = await _micAllowed();
    if (!mounted) return;
    if (!allowed) {
      AppToast.warning(context, 'Microphone permission is needed to record.');
      return;
    }

    final dir = await (widget.temporaryDirectory ?? getTemporaryDirectory)();
    if (!mounted) return;
    final path = '${dir.path}/txn_${DateTime.now().millisecondsSinceEpoch}.m4a';

    final mimeType = await _startEncoder(path);
    // The recorder would not start at all. Without this the screen sat on
    // "Tap to start recording" as though nothing had been tapped, and a
    // second failure threw out of an async callback with nobody to catch it
    // (audit H20).
    if (mimeType == null) {
      _fail('This phone could not start recording. Try typing it instead.');
      return;
    }

    if (!mounted) return;
    setState(() {
      _stage = VoiceStage.recording;
      _secondsElapsed = 0;
      _pendingMimeType = mimeType;
    });

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _secondsElapsed++);
      if (_secondsElapsed >= maxSeconds) _stopRecording();
    });
  }

  /// Starts the recorder, falling back to Opus, and reports the MIME type it
  /// settled on — or null if neither encoder would start.
  Future<String?> _startEncoder(String path) async {
    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: path,
      );
      return 'audio/aac';
    } catch (error) {
      // Logged rather than swallowed: which encoder a phone refuses is the
      // first thing worth knowing when recording fails on one model and not
      // another (CLAUDE.md never-ignore 11).
      AppLogger.error('voice', 'AAC would not start; trying Opus', error);
    }

    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.opus,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: path,
      );
      return 'audio/ogg';
    } catch (error) {
      AppLogger.error('voice', 'no encoder would start', error);
      return null;
    }
  }

  Future<void> _stopRecording() async {
    // The two-minute timer and a tap can land on the same frame. Moving to
    // processing first makes the second call a no-op, and it is the truth:
    // stopping the recorder is itself work the person is waiting on.
    if (_stage != VoiceStage.recording) return;
    _timer?.cancel();
    setState(() => _stage = VoiceStage.processing);

    String? path;
    try {
      path = await _recorder.stop();
    } catch (error) {
      AppLogger.error('voice', 'the recorder would not stop', error);
    }
    if (!mounted) return;

    if (path == null) {
      _fail("Recording didn't save. Please try again.");
      return;
    }

    await _processRecording(path, _pendingMimeType);
  }

  Future<void> _processRecording(String path, String mimeType) async {
    try {
      final bytes = await File(path).readAsBytes();
      final result = await _extraction.extractFromAudio(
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
          // The app's own wording, never the server's: a 500's body names
          // models and routes (never-ignore rule 11).
          _fail(failure.userMessage);
      }
    } catch (error) {
      // Reading the file can fail on its own — a full disk, a file the OS
      // has already cleared. The `try` here used to have only a `finally`,
      // so a throw left the screen spinning for ever with no way out
      // (CLAUDE.md §3).
      AppLogger.error('voice', 'the recording could not be read', error);
      _fail('That recording could not be read. Please try again.');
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
              if (_stage == VoiceStage.idle || _stage == VoiceStage.recording)
                const VoiceInstructions(),
              const SizedBox(height: 40),
              if (_stage != VoiceStage.error) ...[
                RecordButton(stage: _stage, onTap: _handleMicTap),
                const SizedBox(height: 20),
              ],
              VoiceStatus(
                stage: _stage,
                secondsElapsed: _secondsElapsed,
                maxSeconds: maxSeconds,
                errorMessage: _errorMessage,
              ),
              const SizedBox(height: 40),
              if (_stage == VoiceStage.error)
                VoiceErrorActions(
                  onRetry: () => setState(() {
                    _stage = VoiceStage.idle;
                    _errorMessage = null;
                  }),
                  onTypeInstead: () => Navigator.of(context).pop(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
