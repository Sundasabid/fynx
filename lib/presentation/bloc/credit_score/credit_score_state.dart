import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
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
  const CreditScoreError(this.failure);

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String get message => failure.userMessage;

  @override
  List<Object?> get props => [failure];
}
