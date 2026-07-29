import '../../entities/forwarded_sms.dart';
import '../../repositories/forwarded_sms_repository.dart';

class GetForwardedSms {
  final ForwardedSmsRepository repository;
  const GetForwardedSms(this.repository);

  Future<List<ForwardedSmsEntity>> call() {
    return repository.getForwardedSms();
  }
}
