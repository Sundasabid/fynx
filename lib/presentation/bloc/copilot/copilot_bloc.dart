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

part 'handlers/purchase_handlers.dart';
part 'handlers/challenge_handlers.dart';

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
}
