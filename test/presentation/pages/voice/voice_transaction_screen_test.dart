// Audit reference: AUDIT_REPORT.md — H20 (a screen that could spin for ever
// and said nothing when recording would not start), M9 (490-line screen)
// and H8 (no widget test).
//
// Guards for what it used to do: a throw while reading the recording escaped
// a `try` that had only a `finally`, leaving the spinner up with no way out;
// a phone whose encoders both refused threw out of an async callback and
// left the screen looking untouched; the mic button was an unlabelled
// GestureDetector; and its pulse ran for the life of the screen, idle or
// not, through "remove animations" and all.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/data/services/voice_extraction_service.dart';
import 'package:penny/presentation/pages/voice/voice_transaction_screen.dart';
import 'package:penny/presentation/pages/voice/widgets/record_button.dart';
import 'package:record/record.dart';

import '../../../support/pump_screen.dart';

class _Recorder extends Mock implements AudioRecorder {}

class _Extraction extends Mock implements VoiceExtractionService {}

void main() {
  late _Recorder recorder;
  late _Extraction extraction;
  late Directory tempDir;

  setUpAll(() {
    registerFallbackValue(const RecordConfig(encoder: AudioEncoder.aacLc));
  });

  setUp(() {
    recorder = _Recorder();
    extraction = _Extraction();
    tempDir = Directory.systemTemp.createTempSync('fynx_voice_test');
    when(() => recorder.dispose()).thenAnswer((_) async {});
    when(
      () => recorder.start(any(), path: any(named: 'path')),
    ).thenAnswer((_) async {});
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool micAllowed = true,
    bool disableAnimations = false,
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    await pumpScreen(
      tester,
      VoiceTransactionScreen(
        recorder: recorder,
        extraction: extraction,
        requestMicPermission: () async => micAllowed,
        temporaryDirectory: () async => tempDir,
      ),
      disableAnimations: disableAnimations,
      textScale: textScale,
      size: size,
      brightness: brightness,
    );
    await tester.pump();
  }

  /// Scrolls the mic into view before tapping it.
  ///
  /// At a large font on a small phone the button sits below the fold, and a
  /// tap on an off-screen widget quietly hits nothing.
  Future<void> tapMic(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(RecordButton));
    await tester.pump();
    await tester.tap(find.byType(RecordButton));
    await tester.pump();
    await tester.pump();
  }

  /// Taps stop and lets the whole round trip run.
  ///
  /// Inside [WidgetTester.runAsync] because the screen reads the recording
  /// off disk: real file IO does not complete under the test binding's own
  /// clock, however many frames are pumped. And not `pumpAndSettle`
  /// afterwards, because the processing stage shows an indeterminate
  /// spinner, which never settles.
  Future<void> stopAndProcess(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(RecordButton));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byType(RecordButton));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    await tester.pump();
  }

  /// A recording that exists on disk, so the screen has something to read.
  String writtenRecording() {
    final file = File('${tempDir.path}/recorded.m4a')
      ..writeAsBytesSync([1, 2, 3]);
    return file.path;
  }

  group('starting', () {
    testWidgets('a refused microphone is said, and nothing starts', (
      tester,
    ) async {
      await pump(tester, micAllowed: false);

      await tapMic(tester);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('Microphone permission'), findsOneWidget);
      expect(find.text('Tap to start recording'), findsOneWidget);
      verifyNever(() => recorder.start(any(), path: any(named: 'path')));
    });

    testWidgets('a phone that cannot record at all is told so', (tester) async {
      // Neither encoder will start. This used to throw out of an async
      // callback and leave the screen as if nothing had happened.
      when(
        () => recorder.start(any(), path: any(named: 'path')),
      ).thenThrow(Exception('no encoder'));
      await pump(tester);

      await tapMic(tester);

      expect(find.textContaining('could not start recording'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });

    testWidgets('falls back to the second encoder rather than giving up', (
      tester,
    ) async {
      var attempt = 0;
      when(() => recorder.start(any(), path: any(named: 'path'))).thenAnswer((
        _,
      ) async {
        attempt++;
        if (attempt == 1) throw Exception('no AAC here');
      });
      await pump(tester);

      await tapMic(tester);

      expect(attempt, 2);
      expect(find.text('Tap to stop'), findsOneWidget);
    });

    testWidgets('shows the timer and counts', (tester) async {
      await pump(tester);

      await tapMic(tester);
      expect(find.text('00:00'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('00:01'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('00:02'), findsOneWidget);

      // Left recording, so the timer is cancelled on the way out.
      when(() => recorder.stop()).thenAnswer((_) async => null);
    });

    testWidgets('two impatient taps start one recording, not two', (
      tester,
    ) async {
      // The microphone dialog is left hanging, which is where the second tap
      // used to get in: the stage was still idle, so it started a second
      // recording and orphaned the first one-second timer.
      final permission = Completer<bool>();
      await pumpScreen(
        tester,
        VoiceTransactionScreen(
          recorder: recorder,
          extraction: extraction,
          requestMicPermission: () => permission.future,
          temporaryDirectory: () async => tempDir,
        ),
        disableAnimations: true,
      );
      await tester.pump();

      await tapMic(tester);
      await tapMic(tester);
      permission.complete(true);
      await tester.pump();
      await tester.pump();

      verify(() => recorder.start(any(), path: any(named: 'path'))).called(1);
      expect(find.text('Tap to stop'), findsOneWidget);

      when(() => recorder.stop()).thenAnswer((_) async => null);
    });
  });

  group('stopping', () {
    testWidgets('a recording that did not save is said', (tester) async {
      when(() => recorder.stop()).thenAnswer((_) async => null);
      await pump(tester);

      await tapMic(tester); // start
      await tapMic(tester); // stop

      expect(find.textContaining("didn't save"), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });

    testWidgets('a recording it cannot read does not spin for ever', (
      tester,
    ) async {
      // The file is never written, so reading it throws. The old `try` had
      // only a `finally`, so this left the spinner up with no way out.
      when(
        () => recorder.stop(),
      ).thenAnswer((_) async => '${tempDir.path}/never_written.m4a');
      await pump(tester);

      await tapMic(tester);
      await stopAndProcess(tester);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('could not be read'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });

    testWidgets('a refused extraction shows the app\'s own words', (
      tester,
    ) async {
      when(() => recorder.stop()).thenAnswer((_) async => writtenRecording());
      when(
        () => extraction.extractFromAudio(
          audioBytes: any(named: 'audioBytes'),
          mimeType: any(named: 'mimeType'),
        ),
      ).thenAnswer((_) async => const Err(NetworkFailure()));
      await pump(tester);

      await tapMic(tester);
      await stopAndProcess(tester);

      expect(find.textContaining('internet'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('the recording is deleted whatever the answer was', (
      tester,
    ) async {
      final path = writtenRecording();
      when(() => recorder.stop()).thenAnswer((_) async => path);
      when(
        () => extraction.extractFromAudio(
          audioBytes: any(named: 'audioBytes'),
          mimeType: any(named: 'mimeType'),
        ),
      ).thenAnswer((_) async => const Err(NetworkFailure()));
      await pump(tester);

      await tapMic(tester);
      await stopAndProcess(tester);

      expect(File(path).existsSync(), isFalse);
    });

    testWidgets('Try Again returns to the start', (tester) async {
      when(() => recorder.stop()).thenAnswer((_) async => null);
      await pump(tester);

      await tapMic(tester);
      await tapMic(tester);
      await tester.tap(find.text('Try Again'));
      await tester.pump();

      expect(find.text('Tap to start recording'), findsOneWidget);
      expect(find.text('Try Again'), findsNothing);
    });
  });

  group('the mic button', () {
    testWidgets('says what it will do, to a screen reader', (tester) async {
      await pump(tester);
      final semantics = tester.ensureSemantics();

      expect(find.bySemanticsLabel('Start recording'), findsOneWidget);
      final node = tester.getSemantics(find.byType(RecordButton));
      expect(node.flagsCollection.isButton, isTrue);

      await tapMic(tester);
      expect(find.bySemanticsLabel('Stop recording'), findsOneWidget);

      when(() => recorder.stop()).thenAnswer((_) async => null);
      semantics.dispose();
    });

    testWidgets('does not animate while it sits idle', (tester) async {
      await pump(tester);

      // Would never return if the pulse repeated for the life of the screen,
      // which is what it used to do.
      await tester.pumpAndSettle();

      expect(find.byType(RecordButton), findsOneWidget);
    });

    testWidgets('stops still when the system asks for no animation', (
      tester,
    ) async {
      await pump(tester, disableAnimations: true);

      await tapMic(tester);
      // Recording, and still settles: the pulse and the ripples are off.
      await tester.pumpAndSettle();

      expect(find.text('Tap to stop'), findsOneWidget);
      when(() => recorder.stop()).thenAnswer((_) async => null);
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(tester, textScale: 2.0, size: smallPhone);
      await tester.pumpAndSettle();

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      await pump(tester, brightness: Brightness.light);
      await tester.pumpAndSettle();

      expectNoOverflow(tester);
    });

    testWidgets('an error state fits a small phone at a large font', (
      tester,
    ) async {
      when(
        () => recorder.stop(),
      ).thenAnswer((_) async => '${tempDir.path}/never_written.m4a');
      await pump(tester, textScale: 2.0, size: smallPhone);

      await tapMic(tester);
      await stopAndProcess(tester);

      expect(find.textContaining('could not be read'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
