import '../../core/error/result.dart';
import '../entities/credit_score.dart';

abstract class CreditScoreRepository {
  Future<Result<void>> saveSnapshot(CreditScoreSnapshot snapshot);
  Future<Result<List<CreditScoreSnapshot>>> getRecentSnapshots({int months});
  Future<Result<void>> saveReferralConsent({
    required int score,
    required String band,
  });
}
