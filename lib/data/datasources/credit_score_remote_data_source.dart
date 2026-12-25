import '../../core/network/api_client.dart';
import '../models/credit_score_snapshot_dto.dart';
import '../models/page_envelope.dart';

/// HTTP calls for the stored credit-score history.
///
/// The score itself is still calculated in the app
/// (`lib/domain/usecases/credit_score/`); only the monthly snapshot is
/// stored. Moving the calculation server-side is a worthwhile later step
/// (audit M8) and needs no change here.
class CreditScoreRemoteDataSource {
  const CreditScoreRemoteDataSource(this._client);

  final ApiClient _client;

  /// The last [months] snapshots, newest first.
  Future<List<CreditScoreSnapshotDto>> recent({required int months}) {
    return _client.get(
      '/credit-score/snapshots',
      query: {'months': months},
      fromData: (data) =>
          PageEnvelope.readList(data, CreditScoreSnapshotDto.fromJson),
    );
  }

  /// Upsert by `yyyy-MM`, so recalculating a month replaces its snapshot
  /// instead of adding a second one for the same month.
  Future<void> save(CreditScoreSnapshotDto dto) {
    return _client.send(
      '/credit-score/snapshots/${dto.monthKey}',
      method: 'PUT',
      body: dto.toJson(),
    );
  }

  /// Records that the user agreed to share their score with a lender.
  ///
  /// The score and band are sent as the app showed them, so the consent
  /// record says what was actually on screen when it was given.
  Future<void> saveReferralConsent({
    required int score,
    required String band,
  }) {
    return _client.send(
      '/credit-score/referral-consent',
      body: {'score': score, 'band': band},
    );
  }
}
