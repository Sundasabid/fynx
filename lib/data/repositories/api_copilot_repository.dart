import '../../core/error/result.dart';
import '../../domain/entities/penny_challenge.dart';
import '../../domain/entities/planned_purchase.dart';
import '../../domain/repositories/copilot_repository.dart';
import '../datasources/copilot_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/penny_challenge_dto.dart';
import '../models/planned_purchase_dto.dart';

/// [CopilotRepository] over the REST API.
class ApiCopilotRepository implements CopilotRepository {
  const ApiCopilotRepository(this._remote);

  final CopilotRemoteDataSource _remote;

  @override
  Future<Result<List<PlannedPurchase>>> getPlannedPurchases() {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.purchases();
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<void>> savePlannedPurchase(PlannedPurchase purchase) {
    return DioErrorMapper.guard(
      () => _remote.savePurchase(PlannedPurchaseDto.fromEntity(purchase)),
    );
  }

  @override
  Future<Result<void>> deletePlannedPurchase(String id) =>
      DioErrorMapper.guard(() => _remote.removePurchase(id));

  @override
  Future<Result<List<PennyChallenge>>> getChallenges() {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.challenges();
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<void>> saveChallenge(PennyChallenge challenge) {
    return DioErrorMapper.guard(
      () => _remote.saveChallenge(PennyChallengeDto.fromEntity(challenge)),
    );
  }

  @override
  Future<Result<void>> deleteChallenge(String id) =>
      DioErrorMapper.guard(() => _remote.removeChallenge(id));
}
