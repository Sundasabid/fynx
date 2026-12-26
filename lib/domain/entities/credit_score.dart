import 'package:equatable/equatable.dart';

enum CreditFactorType {
  incomeRegularity,
  spendingDiscipline,
  savingsRate,
  billReliability,
  debtExposure,
}

/// One weighted component of the Credit Score.
///
/// [score] is null when there isn't enough underlying data to assess this
/// factor yet — callers must check [insufficientData] rather than treating a
/// null/zero score as "bad", since that would misrepresent a data gap as a
/// real finding.
class CreditFactor extends Equatable {
  final CreditFactorType type;
  final String label;
  final double weight; // 0-1, the *nominal* weight before redistribution
  final int? score; // 0-100
  final bool insufficientData;
  final String insight;

  const CreditFactor({
    required this.type,
    required this.label,
    required this.weight,
    required this.score,
    required this.insight,
    this.insufficientData = false,
  });

  @override
  List<Object?> get props => [
    type,
    label,
    weight,
    score,
    insufficientData,
    insight,
  ];
}

class CreditScoreEntity extends Equatable {
  /// 0-100. Only meaningful when [hasEnoughData] is true.
  final int overallScore;
  final bool hasEnoughData;
  final List<CreditFactor> factors;
  final DateTime calculatedAt;

  /// Populated by the bloc from stored history — null until a prior month's
  /// snapshot exists to compare against.
  final int? previousMonthScore;

  const CreditScoreEntity({
    required this.overallScore,
    required this.hasEnoughData,
    required this.factors,
    required this.calculatedAt,
    this.previousMonthScore,
  });

  int? get scoreDelta =>
      previousMonthScore == null ? null : overallScore - previousMonthScore!;

  String get band {
    if (overallScore >= 75) return 'Excellent';
    if (overallScore >= 50) return 'Good';
    if (overallScore >= 25) return 'Fair';
    return 'Poor';
  }

  CreditScoreEntity copyWith({
    int? overallScore,
    bool? hasEnoughData,
    List<CreditFactor>? factors,
    DateTime? calculatedAt,
    int? previousMonthScore,
  }) {
    return CreditScoreEntity(
      overallScore: overallScore ?? this.overallScore,
      hasEnoughData: hasEnoughData ?? this.hasEnoughData,
      factors: factors ?? this.factors,
      calculatedAt: calculatedAt ?? this.calculatedAt,
      previousMonthScore: previousMonthScore ?? this.previousMonthScore,
    );
  }

  @override
  List<Object?> get props => [
    overallScore,
    hasEnoughData,
    factors,
    calculatedAt,
    previousMonthScore,
  ];
}

/// A lightweight monthly record used only to compute month-over-month trend.
class CreditScoreSnapshot extends Equatable {
  final String monthKey; // 'yyyy-MM'
  final int overallScore;
  final DateTime savedAt;

  const CreditScoreSnapshot({
    required this.monthKey,
    required this.overallScore,
    required this.savedAt,
  });

  @override
  List<Object?> get props => [monthKey, overallScore, savedAt];
}
