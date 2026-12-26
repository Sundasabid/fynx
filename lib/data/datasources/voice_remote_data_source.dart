import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import '../../core/error/failures.dart';
import '../../core/network/api_client.dart';
import '../models/voice/extracted_transaction.dart';

/// Sends a voice note to the server and gets back what it heard.
///
/// The recording itself never goes anywhere but this one call, and the
/// transcript that comes back is treated as data, not as instructions: the
/// review screen shows it for a person to confirm, and the server validates
/// the fields before they are offered at all (audit H4).
class VoiceRemoteDataSource {
  const VoiceRemoteDataSource(this._client);

  final ApiClient _client;

  /// The largest recording the app will send.
  ///
  /// A minute of speech is well under this; the cap is here so a stuck
  /// recorder cannot try to push ten megabytes up someone's mobile data
  /// before the server refuses it (CLAUDE.md §13).
  static const int maxAudioBytes = 4 * 1024 * 1024;

  Future<ExtractedTransaction> extract({
    required List<int> audioBytes,
    required String mimeType,
  }) async {
    if (audioBytes.isEmpty) {
      throw ValidationFailure(
        message: "That recording came out empty. Try again.",
        debugDetail: 'voice extract: zero bytes',
      );
    }
    if (audioBytes.length > maxAudioBytes) {
      throw ValidationFailure(
        message: 'That recording is too long. Try a shorter one.',
        debugDetail: 'voice extract: ${audioBytes.length} bytes',
      );
    }

    // On another isolate: base64 of a four-megabyte recording is several
    // megabytes of string building, and the screen that called this is
    // showing a recording animation while it happens (audit M8,
    // CLAUDE.md §1).
    final encoded = await Isolate.run(
      () => base64Encode(Uint8List.fromList(audioBytes)),
    );

    return _client.post<ExtractedTransaction>(
      '/ai/voice/extract',
      // base64 rather than multipart: the payload is small, and the one
      // endpoint on the other side wants JSON like every other AI route.
      body: {'audio': encoded, 'mimeType': mimeType},
      fromData: _extracted,
    );
  }

  static ExtractedTransaction _extracted(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'voice extraction was ${data.runtimeType}, not an object',
      );
    }

    return switch (data['status']) {
      'extracted' => ExtractedTransaction.fromJson(
        (data['record'] as Map).cast<String, dynamic>(),
      ),
      // Nothing financial was said. Not an error: people do tap record by
      // mistake, and "I didn't catch a transaction in that" is the answer.
      'notATransaction' => throw ValidationFailure(
        message: "We didn't catch a transaction in that. Try again.",
        debugDetail: 'voice extraction: not a transaction',
      ),
      'rejected' => throw ValidationFailure(
        message: "We couldn't make out the details. Try saying it again.",
        debugDetail:
            'voice extraction rejected: '
            '${(data['problems'] as List?)?.join('; ')}',
      ),
      final unknown => throw ServerFailure(
        debugDetail: 'unknown voice extraction status: $unknown',
      ),
    };
  }
}
