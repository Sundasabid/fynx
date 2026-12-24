import '../../../core/error/result.dart';
import '../../entities/forwarded_sms.dart';
import '../../repositories/forwarded_sms_repository.dart';

class SaveForwardedSms {
  const SaveForwardedSms(this.repository);

  final ForwardedSmsRepository repository;

  Future<Result<void>> call(ForwardedSmsEntity record) =>
      repository.saveForwardedSms(record);
}
