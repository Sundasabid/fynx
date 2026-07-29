import 'package:equatable/equatable.dart';
import '../../../domain/entities/credit_score.dart';

abstract class CreditScoreState extends Equatable {
  const CreditScoreState();
  @override
  List<Object?> get props => [];
}

class CreditScoreInitial extends CreditScoreState {}

class CreditScoreLoading extends CreditScoreState {}

class CreditScoreLoaded extends CreditScoreState {
  final CreditScoreEntity score;
  final bool referralSubmitted;
  final bool isSubmittingReferral;

  const CreditScoreLoaded(
    this.score, {
    this.referralSubmitted = false,
    this.isSubmittingReferral = false,
  });

  CreditScoreLoaded copyWith({
    CreditScoreEntity? score,
    bool? referralSubmitted,
    bool? isSubmittingReferral,
  }) {
    return CreditScoreLoaded(
      score ?? this.score,
      referralSubmitted: referralSubmitted ?? this.referralSubmitted,
      isSubmittingReferral: isSubmittingReferral ?? this.isSubmittingReferral,
    );
  }

  @override
  List<Object?> get props => [score, referralSubmitted, isSubmittingReferral];
}

class CreditScoreError extends CreditScoreState {
  final String message;
  const CreditScoreError(this.message);

  @override
  List<Object?> get props => [message];
}
