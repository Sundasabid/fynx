import '../../../domain/entities/forwarded_sms.dart';

abstract class ForwardedSmsState {}

class ForwardedSmsInitial extends ForwardedSmsState {}

class ForwardedSmsLoading extends ForwardedSmsState {}

class ForwardedSmsFailure extends ForwardedSmsState {
  final String message;
  ForwardedSmsFailure(this.message);
}

class ForwardedSmsLoaded extends ForwardedSmsState {
  final List<ForwardedSmsEntity> records;
  ForwardedSmsLoaded(this.records);
}
