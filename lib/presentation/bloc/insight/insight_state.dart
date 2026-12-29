import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../domain/entities/insight.dart';

abstract class InsightState extends Equatable {
  const InsightState();

  @override
  List<Object?> get props => [];
}

class InsightInitial extends InsightState {}

class InsightLoading extends InsightState {}

class InsightLoaded extends InsightState {
  final List<InsightEntity> insights;
  final String? aiCoachNote;
  final String? dailyTip;
  final String? dynamicNarrative;
  final bool isAiLoading;

  /// The specific insight that should trigger a global popup alert
  final InsightEntity? pendingAlert;

  /// IDs of insights that the user has manually dismissed
  final Set<String> dismissedIds;

  const InsightLoaded({
    required this.insights,
    this.aiCoachNote,
    this.dailyTip,
    this.dynamicNarrative,
    this.isAiLoading = false,
    this.pendingAlert,
    this.dismissedIds = const {},
  });

  /// Returns only insights that aren't dismissed
  List<InsightEntity> get visibleInsights =>
      insights.where((i) => !dismissedIds.contains(i.id)).toList();

  @override
  List<Object?> get props => [
    insights,
    aiCoachNote,
    dailyTip,
    dynamicNarrative,
    isAiLoading,
    pendingAlert,
    dismissedIds,
  ];

  InsightLoaded copyWith({
    List<InsightEntity>? insights,
    String? aiCoachNote,
    String? dailyTip,
    String? dynamicNarrative,
    bool? isAiLoading,
    InsightEntity? pendingAlert,
    bool clearPendingAlert = false,
    Set<String>? dismissedIds,
  }) {
    return InsightLoaded(
      insights: insights ?? this.insights,
      aiCoachNote: aiCoachNote ?? this.aiCoachNote,
      dailyTip: dailyTip ?? this.dailyTip,
      dynamicNarrative: dynamicNarrative ?? this.dynamicNarrative,
      isAiLoading: isAiLoading ?? this.isAiLoading,
      pendingAlert: clearPendingAlert
          ? null
          : (pendingAlert ?? this.pendingAlert),
      dismissedIds: dismissedIds ?? this.dismissedIds,
    );
  }
}

/// The engine itself failed, which is the one way this screen can have
/// nothing to show and no explanation for it.
///
/// This state existed but was never emitted: a failure inside the isolate
/// left the bloc in [InsightLoading] and the screen on a spinner that never
/// stopped (audit H8, CLAUDE.md §3).
class InsightError extends InsightState {
  const InsightError(this.failure);

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String get message => failure.userMessage;

  @override
  List<Object?> get props => [failure];
}
