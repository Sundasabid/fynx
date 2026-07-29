import 'package:equatable/equatable.dart';

abstract class CreditScoreEvent extends Equatable {
  const CreditScoreEvent();
  @override
  List<Object?> get props => [];
}

class LoadCreditScoreRequested extends CreditScoreEvent {
  const LoadCreditScoreRequested();
}

/// Fired after the user explicitly confirms the consent sheet — this is the
/// only path that shares the score with a lending partner.
class SubmitLenderReferral extends CreditScoreEvent {
  const SubmitLenderReferral();
}
