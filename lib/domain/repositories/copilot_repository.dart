import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/penny_challenge.dart';
import '../entities/planned_purchase.dart';

abstract class CopilotRepository {
  /// Every planned purchase, newest first, capped at
  /// [kBoundedCollectionLimit].
  Future<Result<List<PlannedPurchase>>> getPlannedPurchases();
  Future<Result<void>> savePlannedPurchase(PlannedPurchase purchase);
  Future<Result<void>> deletePlannedPurchase(String id);

  /// Every challenge, newest week first, capped at
  /// [kBoundedCollectionLimit].
  Future<Result<List<PennyChallenge>>> getChallenges();
  Future<Result<void>> saveChallenge(PennyChallenge challenge);
  Future<Result<void>> deleteChallenge(String id);
}
