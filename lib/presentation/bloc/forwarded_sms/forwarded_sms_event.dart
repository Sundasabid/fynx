import '../../../domain/entities/forwarded_sms.dart';

abstract class ForwardedSmsEvent {}

class GetForwardedSmsRequested extends ForwardedSmsEvent {}

class SaveForwardedSmsRequested extends ForwardedSmsEvent {
  final ForwardedSmsEntity record;
  SaveForwardedSmsRequested(this.record);
}

class DeleteForwardedSmsRequested extends ForwardedSmsEvent {
  final ForwardedSmsEntity record;
  DeleteForwardedSmsRequested(this.record);
}
