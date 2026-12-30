import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/error/result.dart';
import '../../../core/utils/app_logger.dart';
import '../../../domain/entities/planned_purchase.dart';
import '../../../domain/entities/penny_challenge.dart';
import '../../../domain/entities/transaction.dart';
import '../../../domain/repositories/chat_repository.dart';
import '../../../domain/repositories/copilot_repository.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../transaction_bloc.dart';
import 'copilot_event.dart';
import 'copilot_state.dart';
import '../../../domain/entities/user.dart';
import 'package:uuid/uuid.dart';
import 'package:penny/core/money/money.dart';

class CopilotBloc extends Bloc<CopilotEvent, CopilotState> {
  final TransactionBloc transactionBloc;
  final ChatRepository chatRepository;
  final CopilotRepository copilotRepository;
  final AuthRepository authRepository;
  StreamSubscription? _txSub;
  StreamSubscription<UserEntity>? _userSub;

  /// The code the amounts in the AI prompt are written in.
  ///
  /// The prompt said `PKR` whatever currency the account was set to, so the
  /// model was told the wrong unit for the person's own money and answered
  /// in it (audit H18).
  String _currencyCode = 'PKR';

  /// Guards the accept/complete round trip. Bloc processes events
  /// concurrently by default, so a double-tap would otherwise fire two
  /// award calls: the server rejects the second with a 409 (the reward is
  /// still paid exactly once), but the user would see a failure toast for an
  /// action that in fact succeeded.
  bool _challengeActionInFlight = false;

  CopilotBloc({
    required this.transactionBloc,
    required this.chatRepository,
    required this.copilotRepository,
    required this.authRepository,
  }) : super(CopilotInitial()) {
    on<LoadCopilotRequested>(_onLoad);
    on<AddPlannedPurchase>(_onAddPurchase);
    on<RemovePlannedPurchase>(_onRemovePurchase);
    on<AcceptChallenge>(_onAcceptChallenge);
    on<CompleteChallenge>(_onCompleteChallenge);
    on<GenerateNewChallenge>(_onGenerateChallenge);

    _userSub = authRepository.user.listen((user) {
      _currencyCode = user.currency ?? 'PKR';
    });

    // Reactive: re-calculate when transactions change
    _txSub = transactionBloc.stream.listen((txState) {
      if (!txState.isLoading) {
        add(const LoadCopilotRequested());
      }
    });

    add(const LoadCopilotRequested());
  }

  @override
  Future<void> close() {
    _txSub?.cancel();
    _userSub?.cancel();
    return super.close();
  }

  Future<void> _onLoad(
    LoadCopilotRequested event,
    Emitter<CopilotState> emit,
  ) async {
    final transactions = transactionBloc.state.recentTransactions;

    // Load persisted data
    final purchases = await copilotRepository.getPlannedPurchases();
    if (purchases case Err(:final failure)) {
      emit(CopilotError(failure));
      return;
    }
    final allChallenges = await copilotRepository.getChallenges();
    if (allChallenges case Err(:final failure)) {
      emit(CopilotError(failure));
      return;
    }

    final challenges = allChallenges.valueOr(const []);
    final activeChallenge = _detectActiveChallenge(challenges);

    final score = _calculateHealthScore(transactions);
    final subs = _detectSubscriptions(transactions);
    final totalFixedMinor = subs.fold(
      0,
      (total, s) => total + s.avgAmountMinor,
    );
    final dailySpendMinor = _getDailySpendThisMonthMinor(transactions);
    final projectedMinor = _getProjectedMonthEndMinor(transactions);

    emit(
      CopilotLoaded(
        healthScore: score,
        purchases: purchases.valueOr(const []),
        challenges: challenges,
        activeChallenge: activeChallenge,
        isChallengeLoading: false,
        subscriptions: subs,
        totalFixedCostsMinor: totalFixedMinor,
        actualDailySpendMinor: dailySpendMinor,
        projectedMonthEndMinor: projectedMinor,
      ),
    );
  }

  PennyChallenge? _detectActiveChallenge(List<PennyChallenge> challenges) {
    if (challenges.isEmpty) return null;
    // Active is the latest one that is NOT completed and was started within the last 7 days
    final now = DateTime.now();
    final latest = challenges.first; // sorted by weekStart desc
    if (!latest.isCompleted && now.difference(latest.weekStart).inDays < 7) {
      return latest;
    }
    return null;
  }

  Future<void> _onAddPurchase(
    AddPlannedPurchase event,
    Emitter<CopilotState> emit,
  ) async {
    if (state is! CopilotLoaded) return;
    final s = state as CopilotLoaded;

    final newPurchase = PlannedPurchase(
      // A device-side UUID: a clock-based id collides the moment two
      // devices add a purchase in the same millisecond (audit M5).
      id: const Uuid().v4(),
      name: event.name,
      amountMinor: event.amountMinor,
      targetDate: event.targetDate,
      createdAt: DateTime.now(),
      isAiLoading: true,
    );

    emit(s.copyWith(purchases: [...s.purchases, newPurchase]));

    // Build financial context for AI
    final transactions = transactionBloc.state.recentTransactions;
    final expenses = transactions.where((t) => !t.isIncome).toList();
    final income = transactions.where((t) => t.isIncome).toList();
    final totalInMinor = income.fold(0, (total, t) => total + t.amountMinor);
    final totalOutMinor = expenses.fold(0, (total, t) => total + t.amountMinor);
    final balanceMinor = totalInMinor - totalOutMinor;

    // Category breakdown. Summed as minor units, written into the prompt
    // as major ones — the model reasons about what it reads.
    final catSpend = <String, int>{};
    for (final tx in expenses) {
      catSpend[tx.category] = (catSpend[tx.category] ?? 0) + tx.amountMinor;
    }
    final catSummary = catSpend.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCats = catSummary
        .take(6)
        .map((e) => '${e.key}: ${Money.format(e.value)} $_currencyCode')
        .join(', ');

    final daysUntil = event.targetDate.difference(DateTime.now()).inDays;

    // Save the purchase before asking the AI about it, so the row exists
    // whether or not the advice arrives.
    await _save(newPurchase, 'planned purchase not saved');

    final plan = await chatRepository.getPurchasePlan(
      purchaseName: event.name,
      amountMinor: event.amountMinor,
      targetDate: event.targetDate,
      financialSummary:
          'Balance: ${Money.format(balanceMinor)} $_currencyCode. '
          'Monthly categories: $topCats. '
          'Days until target: $daysUntil.',
    );

    // A failed plan shows an apology on the card, never the upstream error
    // text (audit H2).
    final advised = newPurchase.copyWith(
      aiAdvice: plan.valueOrNull ?? 'Fynx couldn\'t generate a plan right now.',
      isAiLoading: false,
    );
    await _save(advised, 'purchase plan not saved');

    if (state case final CopilotLoaded current) {
      final updatedList = current.purchases
          .map((p) => p.id == newPurchase.id ? advised : p)
          .toList();
      emit(current.copyWith(purchases: updatedList));
    }
  }

  /// Writes a planned purchase, logging rather than hiding a storage error:
  /// the card is already on screen and the next load re-reads the truth.
  Future<void> _save(PlannedPurchase purchase, String context) async {
    if (await copilotRepository.savePlannedPurchase(purchase) case Err(
      :final failure,
    )) {
      AppLogger.error('copilot', context, failure);
    }
  }

  Future<void> _onRemovePurchase(
    RemovePlannedPurchase event,
    Emitter<CopilotState> emit,
  ) async {
    if (state is! CopilotLoaded) return;
    final s = state as CopilotLoaded;

    // The card stays put when the delete fails, so a second tap retries it
    // instead of the list and the backend drifting apart.
    if (await copilotRepository.deletePlannedPurchase(event.purchaseId)
        case Err(:final failure)) {
      AppLogger.error('copilot', 'planned purchase not deleted', failure);
      return;
    }

    emit(
      s.copyWith(
        purchases: s.purchases.where((p) => p.id != event.purchaseId).toList(),
      ),
    );
  }

  Future<void> _onAcceptChallenge(
    AcceptChallenge event,
    Emitter<CopilotState> emit,
  ) async {
    if (state is! CopilotLoaded) return;
    final s = state as CopilotLoaded;
    final challenge = s.activeChallenge;
    if (challenge == null || challenge.isAccepted) return;
    if (_challengeActionInFlight) return;
    _challengeActionInFlight = true;

    // The server owns this transition. award-onyx-points sets `isAccepted`
    // and credits the fixed +10 in one database transaction, and the server
    // rejects any client write to that field (audit H9), so
    // there is nothing to save from here. It also means a failed call left
    // the challenge genuinely un-accepted — the UI must say so rather than
    // show a state the server does not have.
    final awarded = await authRepository.awardOnyxPoints(
      reason: 'challenge_accepted',
      challengeId: challenge.id,
    );
    _challengeActionInFlight = false;

    if (awarded case Err(:final failure)) {
      AppLogger.error('copilot', 'challenge accept failed', failure);
      emit(
        s.copyWith(
          challengeActionError:
              "Couldn't accept the challenge. Please try again.",
        ),
      );
      emit(s);
      return;
    }

    final updatedChallenge = challenge.copyWith(isAccepted: true);
    final updatedList = s.challenges
        .map((c) => c.id == updatedChallenge.id ? updatedChallenge : c)
        .toList();
    emit(
      s.copyWith(activeChallenge: updatedChallenge, challenges: updatedList),
    );
  }

  Future<void> _onCompleteChallenge(
    CompleteChallenge event,
    Emitter<CopilotState> emit,
  ) async {
    if (state is! CopilotLoaded) return;
    final s = state as CopilotLoaded;
    final challenge = s.activeChallenge;
    if (challenge == null || !challenge.isAccepted || challenge.isCompleted) {
      return;
    }
    if (_challengeActionInFlight) return;
    _challengeActionInFlight = true;

    // Same as accept: the server sets `isCompleted` and `completedAt` and
    // credits the fixed +100 in one transaction (audit H9). It also enforces
    // accept-before-complete, so this is not the only guard.
    final awarded = await authRepository.awardOnyxPoints(
      reason: 'challenge_completed',
      challengeId: challenge.id,
    );
    _challengeActionInFlight = false;

    if (awarded case Err(:final failure)) {
      AppLogger.error('copilot', 'challenge completion failed', failure);
      emit(
        s.copyWith(
          challengeActionError:
              "Couldn't mark the challenge complete. Please try again.",
        ),
      );
      emit(s);
      return;
    }

    // `completedAt` is set server-side; this local value is only for the
    // current frame and is replaced by the stored one on the next load.
    final updatedChallenge = challenge.copyWith(
      isCompleted: true,
      completedAt: DateTime.now(),
    );
    final updatedList = s.challenges
        .map((c) => c.id == updatedChallenge.id ? updatedChallenge : c)
        .toList();
    emit(
      s.copyWith(activeChallenge: updatedChallenge, challenges: updatedList),
    );
  }

  Future<void> _onGenerateChallenge(
    GenerateNewChallenge event,
    Emitter<CopilotState> emit,
  ) async {
    if (state is! CopilotLoaded) return;
    final s = state as CopilotLoaded;

    // IF refreshing and current isn't accepted, delete it to keep history clean
    final previous = s.activeChallenge;
    if (previous != null && !previous.isAccepted) {
      if (await copilotRepository.deleteChallenge(previous.id) case Err(
        :final failure,
      )) {
        AppLogger.error('copilot', 'old challenge not removed', failure);
      }
    }

    emit(s.copyWith(isChallengeLoading: true, clearChallenge: true));

    final transactions = transactionBloc.state.recentTransactions;
    final expenses = transactions.where((t) => !t.isIncome).toList();
    final catSpend = <String, int>{};
    for (final tx in expenses) {
      catSpend[tx.category] = (catSpend[tx.category] ?? 0) + tx.amountMinor;
    }
    final summary = catSpend.entries
        .take(5)
        .map((e) => '${e.key}: ${Money.format(e.value)} $_currencyCode')
        .join(', ');

    final generated = await chatRepository.generateWeeklyChallenge(
      spendingSummary: summary,
    );

    // A canned challenge beats an error message: the user still has
    // something to do this week (audit H2).
    final PennyChallenge challenge;
    switch (generated) {
      case Ok(:final value):
        challenge = _parseChallenge(value);
      case Err(:final failure):
        AppLogger.error('copilot', 'challenge not generated', failure);
        challenge = _fallbackChallenge();
    }

    if (await copilotRepository.saveChallenge(challenge) case Err(
      :final failure,
    )) {
      AppLogger.error('copilot', 'challenge not saved', failure);
    }

    if (state case final CopilotLoaded current) {
      // Also remove the deleted challenge from the local list if it was there
      final filteredChallenges = current.challenges
          .where((c) => c.id != (previous?.id ?? ''))
          .toList();

      emit(
        current.copyWith(
          activeChallenge: challenge,
          challenges: [challenge, ...filteredChallenges],
          isChallengeLoading: false,
        ),
      );
    }
  }

  /// Reads the AI's "Title | Description" reply.
  PennyChallenge _parseChallenge(String text) {
    final parts = text.split('|');
    return PennyChallenge(
      id: const Uuid().v4(),
      title: parts[0].trim(),
      description: parts.length > 1
          ? parts[1].trim()
          : 'Complete this challenge to boost your Health Score!',
      weekStart: DateTime.now(),
    );
  }

  /// One of a few hand-written challenges, for when the AI is unreachable.
  PennyChallenge _fallbackChallenge() {
    const fallbacks = [
      (
        // No figure: this is a canned fallback, and the app has no business
        // naming a threshold in a currency it has not been told (H18).
        title: 'The 24-Hour Rule',
        description: 'Wait a day before any non-essential purchase this week.',
      ),
      (
        title: 'Subscription Review',
        description:
            'Find and cancel one recurring service you no longer truly need.',
      ),
      (
        title: 'Meatless Monday',
        description:
            'Try cooking a vegetarian meal this Monday to save on grocery costs.',
      ),
    ];

    final now = DateTime.now();
    final pick = fallbacks[now.second % fallbacks.length];
    return PennyChallenge(
      id: const Uuid().v4(),
      title: pick.title,
      description: pick.description,
      weekStart: now,
    );
  }

  // ---------------------------------------------------------------------------
  // CALCULATIONS
  // ---------------------------------------------------------------------------

  int _calculateHealthScore(List<TransactionEntity> transactions) {
    if (transactions.isEmpty) return 50;

    final expenses = transactions.where((t) => !t.isIncome).toList();
    final income = transactions.where((t) => t.isIncome).toList();
    final totalInMinor = income.fold(0, (total, t) => total + t.amountMinor);
    final totalOutMinor = expenses.fold(0, (total, t) => total + t.amountMinor);

    // 1. Savings Rate (40% weight)
    double savingsScore = 0;
    if (totalInMinor > 0) {
      final rate = ((totalInMinor - totalOutMinor) / totalInMinor).clamp(
        0.0,
        1.0,
      );
      savingsScore = rate * 100;
    }

    // 2. Spending Consistency (30% weight) — low variance = good
    double consistencyScore = 50;
    if (expenses.length > 5) {
      final amounts = expenses.map((e) => e.amountMinor).toList();
      final avg = amounts.reduce((a, b) => a + b) / amounts.length;
      final variance =
          amounts.map((a) => (a - avg) * (a - avg)).reduce((a, b) => a + b) /
          amounts.length;
      final stdDev = variance > 0 ? (variance * 0.5) : 0.0; // approximate
      consistencyScore = (100 - (stdDev / avg * 100)).clamp(0.0, 100.0);
    }

    // 3. Activity Score (30% weight) — are they logging regularly?
    double activityScore = 0;
    final now = DateTime.now();
    final last30 = transactions
        .where(
          (t) => t.dateTime.isAfter(now.subtract(const Duration(days: 30))),
        )
        .length;
    activityScore = (last30 / 30 * 100).clamp(0.0, 100.0);

    final score =
        (savingsScore * 0.4 + consistencyScore * 0.3 + activityScore * 0.3)
            .round();
    return score.clamp(0, 100);
  }

  List<DetectedSubscription> _detectSubscriptions(
    List<TransactionEntity> transactions,
  ) {
    final expenses = transactions.where((t) => !t.isIncome).toList();
    final merchantCount = <String, List<int>>{};

    for (final tx in expenses) {
      final key = tx.merchant.toLowerCase().trim();
      if (key.isEmpty || key == 'unknown') continue;
      merchantCount.putIfAbsent(key, () => []).add(tx.amountMinor);
    }

    final subs = <DetectedSubscription>[];
    for (final entry in merchantCount.entries) {
      if (entry.value.length >= 3) {
        // At least 3 transactions = recurring
        final avgMinor =
            entry.value.reduce((a, b) => a + b) ~/ entry.value.length;
        subs.add(
          DetectedSubscription(
            merchant: entry.key[0].toUpperCase() + entry.key.substring(1),
            avgAmountMinor: avgMinor,
            occurrences: entry.value.length,
          ),
        );
      }
    }
    subs.sort((a, b) => b.avgAmountMinor.compareTo(a.avgAmountMinor));
    return subs.take(10).toList();
  }

  List<int> _getDailySpendThisMonthMinor(List<TransactionEntity> transactions) {
    final now = DateTime.now();
    final daysElapsed = now.day;
    final dailySpend = List<int>.filled(daysElapsed, 0);

    for (final tx in transactions) {
      if (tx.isIncome) continue;
      if (tx.dateTime.month == now.month && tx.dateTime.year == now.year) {
        final dayIndex = tx.dateTime.day - 1;
        if (dayIndex >= 0 && dayIndex < daysElapsed) {
          dailySpend[dayIndex] += tx.amountMinor;
        }
      }
    }
    return dailySpend;
  }

  int _getProjectedMonthEndMinor(List<TransactionEntity> transactions) {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final expenses = transactions
        .where(
          (t) =>
              !t.isIncome &&
              t.dateTime.month == now.month &&
              t.dateTime.year == now.year,
        )
        .toList();

    if (expenses.isEmpty || now.day < 3) return 0;

    final totalSoFarMinor = expenses.fold(
      0,
      (total, t) => total + t.amountMinor,
    );
    return (totalSoFarMinor ~/ now.day) * daysInMonth;
  }
}
