import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/credit_score.dart';
import '../../../domain/repositories/credit_score_repository.dart';
import '../../../domain/usecases/credit_score/calculate_credit_score.dart';
import '../budget/budget_bloc.dart';
import '../debt/debt_bloc.dart';
import '../transaction_bloc.dart';
import '../vault/vault_bloc.dart';
import 'credit_score_event.dart';
import 'credit_score_state.dart';

class CreditScoreBloc extends Bloc<CreditScoreEvent, CreditScoreState> {
  final TransactionBloc transactionBloc;
  final VaultBloc vaultBloc;
  final DebtBloc debtBloc;
  final BudgetBloc budgetBloc;
  final CreditScoreRepository repository;

  late final StreamSubscription _txSub;
  late final StreamSubscription _vaultSub;
  late final StreamSubscription _debtSub;
  late final StreamSubscription _budgetSub;

  CreditScoreBloc({
    required this.transactionBloc,
    required this.vaultBloc,
    required this.debtBloc,
    required this.budgetBloc,
    required this.repository,
  }) : super(CreditScoreInitial()) {
    on<LoadCreditScoreRequested>(_onLoad);
    on<SubmitLenderReferral>(_onSubmitReferral);

    // Reactive: recompute whenever any underlying signal changes, same
    // pattern CopilotBloc uses for the Financial Health Score.
    _txSub = transactionBloc.stream.listen((s) {
      if (!s.isLoading) add(const LoadCreditScoreRequested());
    });
    _vaultSub = vaultBloc.stream.listen((s) {
      if (!s.isLoading) add(const LoadCreditScoreRequested());
    });
    _debtSub = debtBloc.stream.listen((s) {
      if (!s.isLoading) add(const LoadCreditScoreRequested());
    });
    _budgetSub = budgetBloc.stream.listen((s) {
      if (!s.isLoading) add(const LoadCreditScoreRequested());
    });

    add(const LoadCreditScoreRequested());
  }

  @override
  Future<void> close() {
    _txSub.cancel();
    _vaultSub.cancel();
    _debtSub.cancel();
    _budgetSub.cancel();
    return super.close();
  }

  Future<void> _onLoad(
    LoadCreditScoreRequested event,
    Emitter<CreditScoreState> emit,
  ) async {
    try {
      final entity = CreditScoreCalculator.calculate(
        transactions: transactionBloc.state.transactions,
        budgets: budgetBloc.state.budgets,
        debts: debtBloc.state.debts,
        totalSavedInVaults: vaultBloc.state.totalSavedInVaults,
      );

      var finalEntity = entity;
      if (entity.hasEnoughData) {
        finalEntity = await _withTrend(entity);
      }

      emit(CreditScoreLoaded(finalEntity));
    } catch (e) {
      emit(CreditScoreError(e.toString()));
    }
  }

  /// Persists this month's snapshot and, if a snapshot for the exact
  /// previous calendar month exists, attaches it as [previousMonthScore] —
  /// never a snapshot from further back, so the UI never mislabels an
  /// older score as "last month".
  Future<CreditScoreEntity> _withTrend(CreditScoreEntity entity) async {
    final now = DateTime.now();
    final monthKey = _monthKey(now);
    final previousMonthKey = _monthKey(DateTime(now.year, now.month - 1));

    await repository.saveSnapshot(
      CreditScoreSnapshot(monthKey: monthKey, overallScore: entity.overallScore, savedAt: now),
    );

    final history = await repository.getRecentSnapshots(months: 3);
    CreditScoreSnapshot? previous;
    for (final s in history) {
      if (s.monthKey == previousMonthKey) {
        previous = s;
        break;
      }
    }

    return entity.copyWith(previousMonthScore: previous?.overallScore);
  }

  Future<void> _onSubmitReferral(
    SubmitLenderReferral event,
    Emitter<CreditScoreState> emit,
  ) async {
    if (state is! CreditScoreLoaded) return;
    final s = state as CreditScoreLoaded;
    if (s.referralSubmitted || s.isSubmittingReferral) return;

    emit(s.copyWith(isSubmittingReferral: true));
    try {
      await repository.saveReferralConsent(
        score: s.score.overallScore,
        band: s.score.band,
      );
      emit(s.copyWith(referralSubmitted: true, isSubmittingReferral: false));
    } catch (e) {
      emit(s.copyWith(isSubmittingReferral: false));
    }
  }

  static String _monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
