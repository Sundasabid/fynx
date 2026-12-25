import '../../core/error/result.dart';
import '../../domain/entities/credit_score.dart';
import '../../domain/repositories/credit_score_repository.dart';
import '../datasources/credit_score_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/credit_score_snapshot_dto.dart';

/// [CreditScoreRepository] over the REST API.
class ApiCreditScoreRepository implements CreditScoreRepository {
  const ApiCreditScoreRepository(this._remote);

  final CreditScoreRemoteDataSource _remote;

  @override
  Future<Result<void>> saveSnapshot(CreditScoreSnapshot snapshot) {
    return DioErrorMapper.guard(
      () => _remote.save(CreditScoreSnapshotDto.fromEntity(snapshot)),
    );
  }

  @override
  Future<Result<List<CreditScoreSnapshot>>> getRecentSnapshots({
    int months = 6,
  }) {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.recent(months: months.clamp(1, 36));
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<void>> saveReferralConsent({
    required int score,
    required String band,
  }) {
    return DioErrorMapper.guard(
      () => _remote.saveReferralConsent(score: score, band: band),
    );
  }
}
