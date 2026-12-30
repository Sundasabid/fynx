part of '../copilot_bloc.dart';

/// Challenges: accepting, completing and generating one.
///
/// A part file, not a second bloc: one bloc held the handlers for
/// three features and ran to 440 lines (audit M9). The handlers keep
/// private access to the bloc's own fields this way, and each feature
/// reads on its own.
extension _ChallengeHandlers on CopilotBloc {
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
