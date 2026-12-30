part of '../copilot_bloc.dart';

/// Purchase plans: adding one, with its AI advice, and removing it.
///
/// A part file, not a second bloc: one bloc held the handlers for
/// three features and ran to 440 lines (audit M9). The handlers keep
/// private access to the bloc's own fields this way, and each feature
/// reads on its own.
extension _PurchaseHandlers on CopilotBloc {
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
}
