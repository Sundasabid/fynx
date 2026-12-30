import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/insight_engine.dart';
import '../../../domain/entities/insight.dart';
import '../../../domain/entities/transaction.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../domain/entities/user.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/repositories/chat_repository.dart';
import '../transaction_bloc.dart';
import 'insight_event.dart';
import 'insight_state.dart';
import 'package:penny/core/money/money.dart';

class InsightBloc extends Bloc<InsightEvent, InsightState> {
  final TransactionBloc transactionBloc;
  final ChatRepository chatRepository;
  final AuthRepository authRepository;

  StreamSubscription? _transactionSubscription;
  StreamSubscription<UserEntity>? _userSubscription;

  /// The currency the generated sentences are written in.
  ///
  /// Kept here rather than read at each use because this bloc also
  /// regenerates on its own when a transaction lands, with no widget and no
  /// context in sight (audit H18).
  String _currencySymbol = CurrencyHelper.getSymbol('PKR');
  DateTime? _lastAiUpdateDate;
  int _lastTransactionCount = 0;
  final Set<String> _dismissedIds = {};
  final Set<String> _notifiedIds =
      {}; // Track which high-priority insights we've already alerted on

  InsightBloc({
    required this.transactionBloc,
    required this.chatRepository,
    required this.authRepository,
  }) : super(InsightInitial()) {
    on<GenerateInsightsRequested>(_onGenerateInsights);
    on<DismissInsightRequested>(_onDismissInsight);
    on<ClearPendingAlertRequested>(_onClearPendingAlert);
    on<ClearAllAlertsRequested>(_onClearAllAlerts);

    _userSubscription = authRepository.user.listen((user) {
      _currencySymbol = CurrencyHelper.getSymbol(user.currency ?? 'PKR');
    });

    // Make it Reactive: Listen to TransactionBloc
    _transactionSubscription = transactionBloc.stream.listen((
      transactionState,
    ) {
      if (!transactionState.isLoading) {
        add(GenerateInsightsRequested(month: DateTime.now()));
      }
    });

    // Initial trigger in case it's already loaded
    if (!transactionBloc.state.isLoading) {
      add(GenerateInsightsRequested(month: DateTime.now()));
    }
  }

  @override
  Future<void> close() {
    _transactionSubscription?.cancel();
    _userSubscription?.cancel();
    return super.close();
  }

  void _onDismissInsight(
    DismissInsightRequested event,
    Emitter<InsightState> emit,
  ) {
    if (state is InsightLoaded) {
      _dismissedIds.add(event.insightId);
      final s = state as InsightLoaded;
      emit(s.copyWith(dismissedIds: Set.from(_dismissedIds)));
    }
  }

  void _onClearPendingAlert(
    ClearPendingAlertRequested event,
    Emitter<InsightState> emit,
  ) {
    if (state is InsightLoaded) {
      emit((state as InsightLoaded).copyWith(clearPendingAlert: true));
    }
  }

  void _onClearAllAlerts(
    ClearAllAlertsRequested event,
    Emitter<InsightState> emit,
  ) {
    if (state is InsightLoaded) {
      final s = state as InsightLoaded;
      final highPriorityIds = s.insights
          .where((i) => i.priority == InsightPriority.high)
          .map((i) => i.id)
          .toList();

      _dismissedIds.addAll(highPriorityIds);
      emit(s.copyWith(dismissedIds: Set.from(_dismissedIds)));
    }
  }

  Future<void> _onGenerateInsights(
    GenerateInsightsRequested event,
    Emitter<InsightState> emit,
  ) async {
    final transactions = transactionBloc.state.recentTransactions;
    // Off the UI isolate: thirty passes over a 200-transaction window is
    // several dropped frames, and this runs again after every entry the user
    // adds (audit M8).
    //
    // Guarded, because an isolate that dies takes the whole handler with it.
    // Unhandled, that left the bloc in InsightLoading and the screen on a
    // spinner with no way out (audit H8).
    final List<InsightEntity> localInsights;
    try {
      localInsights = await InsightEngine.generateOffThread(
        transactions: transactions,
        currentMonth: event.month,
        currencySymbol: _currencySymbol,
        // The engine is told how far back the window it was handed reaches,
        // so the sentences that rest on it can say so (audit H33).
        windowDays: transactionBloc.state.windowDays,
      );
    } catch (error) {
      AppLogger.error('insights', 'the engine failed', error);
      emit(InsightError(UnknownFailure(debugDetail: '$error')));
      return;
    }

    // SMART ALERT: Only show popup if transaction count increased (user just logged something)
    final justLogged = transactions.length > _lastTransactionCount;
    _lastTransactionCount = transactions.length;

    // Check for NEW high priority alerts to show as popups
    InsightEntity? pendingAlert;
    if (justLogged) {
      for (var insight in localInsights) {
        if (insight.priority == InsightPriority.high &&
            !_notifiedIds.contains(insight.id) &&
            !_dismissedIds.contains(insight.id)) {
          pendingAlert = insight;
          _notifiedIds.add(insight.id);
          break;
        }
      }
    }

    final now = DateTime.now();
    final isNewDay =
        _lastAiUpdateDate == null ||
        _lastAiUpdateDate!.day != now.day ||
        _lastAiUpdateDate!.month != now.month ||
        _lastAiUpdateDate!.year != now.year;

    // Preserve existing AI items if not a new day
    String? currentCoachNote = state is InsightLoaded
        ? (state as InsightLoaded).aiCoachNote
        : null;
    String? currentDailyTip = state is InsightLoaded
        ? (state as InsightLoaded).dailyTip
        : null;

    final dynNarrative = _generateDynamicNarrative(transactions);

    emit(
      InsightLoaded(
        insights: localInsights,
        aiCoachNote: currentCoachNote,
        dailyTip: currentDailyTip,
        dynamicNarrative: dynNarrative,
        isAiLoading: isNewDay && localInsights.isNotEmpty,
        pendingAlert: pendingAlert,
        dismissedIds: Set.from(_dismissedIds),
      ),
    );

    // Hybrid Part: Fetch Daily Wisdom & Coach Note
    if (isNewDay && localInsights.isNotEmpty) {
      _lastAiUpdateDate = now;

      // Fetch both AI components. Each returns a Result, so a failure here
      // is an encouraging default rather than error text on the dashboard
      // (audit H2) — these are a nice-to-have on top of the local
      // insights, which are already on screen.
      final results = await Future.wait([
        chatRepository.getDailyFinancialTip(),
        chatRepository.getInsightCoachNote(
          insightSummary: localInsights.take(5).map((i) => i.title).join(", "),
        ),
      ]);

      if (state case final InsightLoaded loaded) {
        emit(
          loaded.copyWith(
            dailyTip:
                results[0].valueOrNull ??
                "Every small step towards saving is a win for your future.",
            aiCoachNote:
                results[1].valueOrNull ??
                "Fynx is analyzing your habits—keep up the great work!",
            isAiLoading: false,
          ),
        );
      }
    }
  }

  String _generateDynamicNarrative(List<TransactionEntity> transactions) {
    final now = DateTime.now();
    final hour = now.hour;
    String greeting;
    if (hour < 12) {
      greeting = "Good morning";
    } else if (hour < 17) {
      greeting = "Good afternoon";
    } else {
      greeting = "Good evening";
    }

    if (transactions.isEmpty) {
      return "$greeting! Shall we start logging your first expense?";
    }

    final todayTxs = transactions
        .where(
          (t) =>
              t.dateTime.day == now.day &&
              t.dateTime.month == now.month &&
              t.dateTime.year == now.year &&
              !t.isIncome,
        )
        .toList();

    if (todayTxs.isEmpty) {
      return "$greeting! You haven't spent anything yet today. Keep the streak going!";
    }

    final totalTodayMinor = todayTxs.fold(
      0,
      (total, t) => total + t.amountMinor,
    );
    if (totalTodayMinor > 5000 * Money.minorUnitsPerMajor) {
      return "$greeting! A busy spending day. Fynx is here to help you stay on track.";
    }

    return "$greeting! You've logged ${todayTxs.length} expenses today. Let's see how your week is looking.";
  }
}
