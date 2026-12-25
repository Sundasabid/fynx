import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../models/page_envelope.dart';
import '../models/penny_challenge_dto.dart';
import '../models/planned_purchase_dto.dart';

/// HTTP calls for the co-pilot's two collections.
///
/// Not the shared [BoundedCollectionDataSource]: challenges write a
/// narrower body than they read, because `isAccepted` and `isCompleted` are
/// server-owned (audit H9), and planned purchases have no PATCH at all.
class CopilotRemoteDataSource {
  const CopilotRemoteDataSource(this._client);

  final ApiClient _client;

  // ----------------------------------------------------- purchases ---

  Future<List<PlannedPurchaseDto>> purchases() {
    return _client.get(
      '/purchases',
      query: {'limit': kBoundedCollectionLimit},
      fromData: (data) =>
          PageEnvelope.readList(data, PlannedPurchaseDto.fromJson),
    );
  }

  /// Upsert on the app's own id, which is what `savePlannedPurchase` means:
  /// the screen calls it again with the AI's advice once it arrives.
  Future<void> savePurchase(PlannedPurchaseDto dto) =>
      _client.send('/purchases', body: dto.toJson());

  Future<void> removePurchase(String id) =>
      _client.send('/purchases/$id', method: 'DELETE');

  // ---------------------------------------------------- challenges ---

  Future<List<PennyChallengeDto>> challenges() {
    return _client.get(
      '/challenges',
      query: {'limit': kBoundedCollectionLimit},
      fromData: (data) =>
          PageEnvelope.readList(data, PennyChallengeDto.fromJson),
    );
  }

  /// Writes only the fields the client owns.
  ///
  /// `isAccepted` and `isCompleted` are not sent and would be refused:
  /// they change through `POST /me/onyx-points`, which makes the state
  /// change and awards the points in one database transaction. A client
  /// able to set them could take the reward without doing the thing
  /// (audit H9).
  Future<void> saveChallenge(PennyChallengeDto dto) =>
      _client.send('/challenges', body: dto.toWriteJson());

  Future<void> removeChallenge(String id) =>
      _client.send('/challenges/$id', method: 'DELETE');
}
