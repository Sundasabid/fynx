import '../../core/error/result.dart';
import '../entities/penny_challenge.dart';
import '../entities/planned_purchase.dart';

abstract class CopilotRepository {
  Future<Result<List<PlannedPurchase>>> getPlannedPurchases();
  Future<Result<void>> savePlannedPurchase(PlannedPurchase purchase);
  Future<Result<void>> deletePlannedPurchase(String id);

  Future<Result<List<PennyChallenge>>> getChallenges();
  Future<Result<void>> saveChallenge(PennyChallenge challenge);
  Future<Result<void>> deleteChallenge(String id);
}
