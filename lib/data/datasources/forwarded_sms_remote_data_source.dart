import '../../core/error/failures.dart';
import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../models/forwarded_sms_dto.dart';
import '../models/page_envelope.dart';

/// What `POST /ai/sms/parse` answered.
///
/// Three outcomes, not two: a promotional text is a normal result and a
/// refused parse is a problem to tell the user about, and collapsing them
/// would either hide the error or turn every advert into one.
sealed class SmsParseOutcome {
  const SmsParseOutcome();
}

/// The message was a transaction, and these are its fields.
final class SmsExtracted extends SmsParseOutcome {
  const SmsExtracted(this.record);

  /// `merchant`, `category`, `amountMinor`, `dateTime`, `isIncome` —
  /// already validated server-side against this user's own categories and a
  /// plausible amount and date (audit H4).
  final Map<String, dynamic> record;
}

/// Not a transaction at all. An advert, an OTP, a balance alert.
final class SmsNotATransaction extends SmsParseOutcome {
  const SmsNotATransaction();
}

/// The model answered but the server refused what it produced.
final class SmsRejected extends SmsParseOutcome {
  const SmsRejected(this.problems);

  /// Developer-facing. Never rendered: the user gets the app's own wording.
  final List<String> problems;
}

/// HTTP calls for forwarded bank messages.
class ForwardedSmsRemoteDataSource {
  const ForwardedSmsRemoteDataSource(this._client);

  final ApiClient _client;

  Future<PageResult<ForwardedSmsDto>> page(PageRequest request) {
    return _client.get(
      '/sms',
      query: {'cursor': request.cursor, 'limit': request.limit},
      fromData: (data) => PageEnvelope.read(data, ForwardedSmsDto.fromJson),
    );
  }

  Future<void> save(ForwardedSmsDto dto) =>
      _client.send('/sms', body: dto.toJson());

  Future<void> remove(String id) =>
      _client.send('/sms/$id', method: 'DELETE');

  /// Runs the message through the server's parser.
  ///
  /// The categories are not sent: the server reads this user's own
  /// categories and clamps the result to them, so the app cannot widen what
  /// the model is allowed to pick (audit H4).
  Future<SmsParseOutcome> parse(String rawText) {
    return _client.post<SmsParseOutcome>(
      '/ai/sms/parse',
      body: {'rawText': rawText},
      fromData: _outcome,
    );
  }

  static SmsParseOutcome _outcome(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'parse result was ${data.runtimeType}, not an object',
      );
    }

    return switch (data['status']) {
      'extracted' => SmsExtracted(
        (data['record'] as Map).cast<String, dynamic>(),
      ),
      'notATransaction' => const SmsNotATransaction(),
      'rejected' => SmsRejected([
        for (final problem in (data['problems'] as List? ?? const []))
          '$problem',
      ]),
      final unknown => throw ServerFailure(
        debugDetail: 'unknown parse status: $unknown',
      ),
    };
  }
}
