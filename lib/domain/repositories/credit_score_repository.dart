import '../entities/credit_score.dart';

abstract class CreditScoreRepository {
  Future<void> saveSnapshot(CreditScoreSnapshot snapshot);
  Future<List<CreditScoreSnapshot>> getRecentSnapshots({int months});
  Future<void> saveReferralConsent({required int score, required String band});
}
