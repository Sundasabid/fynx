import 'package:equatable/equatable.dart';

class PennyChallenge extends Equatable {
  final String id;
  final String title;
  final String description;
  final DateTime weekStart;
  final bool isAccepted;
  final bool isCompleted;
  final DateTime? completedAt;

  /// What accepting it is meant to save, in minor units (paise).
  final int? savingsAmountMinor;

  const PennyChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.weekStart,
    this.isAccepted = false,
    this.isCompleted = false,
    this.completedAt,
    this.savingsAmountMinor,
  });

  PennyChallenge copyWith({
    bool? isAccepted,
    bool? isCompleted,
    DateTime? completedAt,
    int? savingsAmountMinor,
  }) {
    return PennyChallenge(
      id: id,
      title: title,
      description: description,
      weekStart: weekStart,
      isAccepted: isAccepted ?? this.isAccepted,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      savingsAmountMinor: savingsAmountMinor ?? this.savingsAmountMinor,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    description,
    weekStart,
    isAccepted,
    isCompleted,
    completedAt,
    savingsAmountMinor,
  ];
}
