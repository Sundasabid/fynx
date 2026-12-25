import '../../core/error/result.dart';
import '../../core/network/api_client.dart';
import '../../domain/entities/subscription.dart';
import '../../domain/repositories/subscription_repository.dart';
import '../datasources/bounded_collection_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/subscription_dto.dart';

/// [SubscriptionRepository] over the REST API.
class ApiSubscriptionRepository implements SubscriptionRepository {
  ApiSubscriptionRepository(ApiClient client)
    : _remote = BoundedCollectionDataSource<SubscriptionDto>(
        client: client,
        path: '/subscriptions',
        fromJson: SubscriptionDto.fromJson,
        toJson: (dto) => dto.toJson(),
        idOf: (dto) => dto.id,
      );

  final BoundedCollectionDataSource<SubscriptionDto> _remote;

  @override
  Future<Result<List<SubscriptionEntity>>> getSubscriptions() {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.all();
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<void>> addSubscription(SubscriptionEntity subscription) =>
      DioErrorMapper.guard(
        () => _remote.add(SubscriptionDto.fromEntity(subscription)),
      );

  @override
  Future<Result<void>> updateSubscription(SubscriptionEntity subscription) =>
      DioErrorMapper.guard(
        () => _remote.update(SubscriptionDto.fromEntity(subscription)),
      );

  @override
  Future<Result<void>> deleteSubscription(String id) =>
      DioErrorMapper.guard(() => _remote.remove(id));
}
