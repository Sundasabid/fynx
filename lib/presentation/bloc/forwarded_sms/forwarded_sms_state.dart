import '../../../core/error/failures.dart';
import '../../../domain/entities/forwarded_sms.dart';

abstract class ForwardedSmsState {}

class ForwardedSmsInitial extends ForwardedSmsState {}

class ForwardedSmsLoading extends ForwardedSmsState {}

class ForwardedSmsFailure extends ForwardedSmsState {
  ForwardedSmsFailure(this.failure);

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String get message => failure.userMessage;
}

class ForwardedSmsLoaded extends ForwardedSmsState {
  ForwardedSmsLoaded(this.records);

  final List<ForwardedSmsEntity> records;
}
