import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/subscription.dart';

abstract class SubscriptionRepository {
  /// Every subscription, capped at [kBoundedCollectionLimit].
  Future<Result<List<SubscriptionEntity>>> getSubscriptions();
  Future<Result<void>> addSubscription(SubscriptionEntity subscription);
  Future<Result<void>> updateSubscription(SubscriptionEntity subscription);
  Future<Result<void>> deleteSubscription(String id);
}
