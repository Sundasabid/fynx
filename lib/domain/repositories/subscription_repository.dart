import '../../core/error/result.dart';
import '../entities/subscription.dart';

abstract class SubscriptionRepository {
  Future<Result<List<SubscriptionEntity>>> getSubscriptions();
  Future<Result<void>> addSubscription(SubscriptionEntity subscription);
  Future<Result<void>> updateSubscription(SubscriptionEntity subscription);
  Future<Result<void>> deleteSubscription(String id);
}
