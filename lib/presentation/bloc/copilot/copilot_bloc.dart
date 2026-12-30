import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/error/result.dart';
import '../../../core/utils/app_logger.dart';
import '../../../domain/entities/detected_subscription.dart';
import '../../../domain/entities/financial_health.dart';
import '../../../domain/entities/planned_purchase.dart';
import '../../../domain/entities/spend_forecast.dart';
import '../../../domain/entities/penny_challenge.dart';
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

    final score = FinancialHealth.from(transactions).score;
    final subs = DetectedSubscription.detect(transactions);
    final totalFixedMinor = subs.fold(
      0,
      (total, s) => total + s.avgAmountMinor,
    );
    final dailySpendMinor = SpendForecast.dailySpendThisMonth(transactions);
    final projectedMinor = SpendForecast.projectedMonthEnd(transactions);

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
}
