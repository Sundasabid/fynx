import '../../../core/error/result.dart';
import '../../entities/forwarded_sms.dart';
import '../../repositories/forwarded_sms_repository.dart';

class GetForwardedSms {
  const GetForwardedSms(this.repository);

  final ForwardedSmsRepository repository;

  Future<Result<List<ForwardedSmsEntity>>> call() =>
      repository.getForwardedSms();
}
