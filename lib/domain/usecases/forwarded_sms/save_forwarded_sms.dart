import '../../entities/forwarded_sms.dart';
import '../../repositories/forwarded_sms_repository.dart';

class SaveForwardedSms {
  final ForwardedSmsRepository repository;
  const SaveForwardedSms(this.repository);

  Future<void> call(ForwardedSmsEntity record) {
    return repository.saveForwardedSms(record);
  }
}
