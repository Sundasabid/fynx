import '../../core/error/result.dart';
import '../datasources/voice_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/voice/extracted_transaction.dart';

/// Turns a voice note into a draft transaction.
///
/// A thin thing on purpose: the recording goes to one endpoint and what
/// comes back is shown on a review screen for the person to confirm. Nothing
/// is written from a recording without that step — speech recognition is
/// wrong often enough, and in more than one language here, that writing
/// straight from it would be putting guesses in someone's ledger.
class VoiceExtractionService {
  const VoiceExtractionService(this._remote);

  final VoiceRemoteDataSource _remote;

  Future<Result<ExtractedTransaction>> extractFromAudio({
    required List<int> audioBytes,
    required String mimeType,
  }) {
    return DioErrorMapper.guard(
      () => _remote.extract(audioBytes: audioBytes, mimeType: mimeType),
      // Speech extraction is a model call behind a model call: the server's
      // own timeout is the one that matters, and the app's usual 20s would
      // cut it off mid-answer.
      timeout: const Duration(seconds: 70),
    );
  }
}
