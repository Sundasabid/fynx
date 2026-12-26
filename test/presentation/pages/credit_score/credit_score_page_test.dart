// What the Credit Score screen shows in each of its states, and that the
// consent step in front of a lender referral actually works (audit H8).
//
// Two real bugs came out of writing this. The lender sheet is pushed as a
// route, so it built outside this screen's BlocProvider and threw
// ProviderNotFoundException the moment it opened — the consent step could
// not be reached at all. And the "still learning" state was a fixed Column,
// which overflowed at a 2x system font on a small phone.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/credit_score.dart';
import 'package:penny/presentation/bloc/credit_score/credit_score_bloc.dart';
import 'package:penny/presentation/bloc/credit_score/credit_score_event.dart';
import 'package:penny/presentation/bloc/credit_score/credit_score_state.dart';
import 'package:penny/presentation/pages/credit_score/credit_score_page.dart';
import 'package:penny/presentation/pages/credit_score/widgets/credit_factor_tile.dart';
import 'package:penny/presentation/pages/copilot/widgets/health_score_ring.dart';

import '../../../support/pump_screen.dart';

class _CreditScoreBloc extends MockBloc<CreditScoreEvent, CreditScoreState>
    implements CreditScoreBloc {}

CreditFactor _factor({
  CreditFactorType type = CreditFactorType.incomeRegularity,
  String label = 'Income regularity',
  double weight = 0.3,
  int? score = 80,
  bool insufficientData = false,
  String insight = 'Your income lands on roughly the same day each month.',
}) => CreditFactor(
  type: type,
  label: label,
  weight: weight,
  score: score,
  insight: insight,
  insufficientData: insufficientData,
);

/// Two factors rather than the real five: the screen is a ListView that
/// builds only what fits, so a longer fixture would push the parts these
/// tests are about off the end of the viewport for no gain.
CreditScoreEntity _score({
  int overallScore = 62,
  bool hasEnoughData = true,
  List<CreditFactor>? factors,
  int? previousMonthScore,
}) => CreditScoreEntity(
  overallScore: overallScore,
  hasEnoughData: hasEnoughData,
  factors:
      factors ??
      [
        _factor(),
        _factor(
          type: CreditFactorType.savingsRate,
          label: 'Savings rate',
          weight: 0.25,
          score: 54,
          insight: 'You keep about a tenth of what comes in.',
        ),
      ],
  calculatedAt: DateTime(2026, 12, 18),
  previousMonthScore: previousMonthScore,
);

/// Builds the screen over a bloc parked in [state].
Future<_CreditScoreBloc> _pump(
  WidgetTester tester,
  CreditScoreState state, {
  Brightness brightness = Brightness.dark,
  double textScale = 1.0,
  Size size = phone,
}) async {
  final bloc = _CreditScoreBloc();
  whenListen(bloc, const Stream<CreditScoreState>.empty(), initialState: state);
  addTearDown(bloc.close);

  await pumpScreen(
    tester,
    BlocProvider<CreditScoreBloc>.value(
      value: bloc,
      child: const CreditScoreView(),
    ),
    brightness: brightness,
    textScale: textScale,
    size: size,
  );
  return bloc;
}

/// Lets the score ring's 1.5s entry animation finish, so a later
/// `pumpAndSettle` is not waiting on it forever.
Future<void> _settleRing(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 1600));

/// Brings [finder] into view, since the screen is a lazily built list.
///
/// scrollUntilVisible stops as soon as the widget exists, which can leave it
/// built but below the fold — a tap then lands on nothing and fails quietly,
/// so ensureVisible finishes the job.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => registerFallbackValue(const LoadCreditScoreRequested()));

  group('the four states', () {
    testWidgets('before the first result, a labelled spinner', (tester) async {
      await _pump(tester, CreditScoreInitial());

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(CircularProgressIndicator)).label,
        contains('Working out your score'),
      );
      expect(find.byType(HealthScoreRing), findsNothing);
    });

    testWidgets('a recompute shows the spinner too, not a stale ring', (
      tester,
    ) async {
      await _pump(tester, CreditScoreLoading());

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(HealthScoreRing), findsNothing);
    });

    testWidgets('a failure shows the friendly message and a way back', (
      tester,
    ) async {
      final bloc = await _pump(
        tester,
        const CreditScoreError(NetworkFailure()),
      );

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const LoadCreditScoreRequested())).called(1);
    });

    testWidgets('shows only the safe half of the failure', (tester) async {
      // debugDetail is where the raw server text goes. It belongs in a log
      // and never on screen (audit H2, CLAUDE.md never-ignore rule 11).
      const failure = ServerFailure(
        debugDetail:
            'PostgresException: relation "credit_scores" does not '
            'exist at character 15',
      );
      await _pump(tester, const CreditScoreError(failure));

      expect(find.text(failure.userMessage), findsOneWidget);
      expect(find.textContaining('PostgresException'), findsNothing);
      expect(find.textContaining('credit_scores'), findsNothing);
    });

    testWidgets('too little history is an explanation, not an empty screen', (
      tester,
    ) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score(hasEnoughData: false, factors: const [])),
      );

      expect(find.text('Your Credit Score is still learning'), findsOneWidget);
      expect(
        find.textContaining('Keep logging income, expenses, and savings'),
        findsOneWidget,
      );
      // The score itself is meaningless here, so it is not shown.
      expect(find.byType(HealthScoreRing), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a scored month shows the ring and one tile per factor', (
      tester,
    ) async {
      await _pump(tester, CreditScoreLoaded(_score()));
      await _settleRing(tester);

      expect(find.byType(HealthScoreRing), findsOneWidget);
      expect(find.text('CREDIT SCORE'), findsOneWidget);
      expect(find.byType(CreditFactorTile), findsNWidgets(2));
      expect(find.text('Income regularity'), findsOneWidget);
      expect(find.text('Savings rate'), findsOneWidget);
      expect(find.text('Updated Dec 18'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });

  group('the month-over-month trend', () {
    testWidgets('is left out entirely when there is no earlier month', (
      tester,
    ) async {
      await _pump(tester, CreditScoreLoaded(_score()));
      await _settleRing(tester);

      expect(find.textContaining('vs last month'), findsNothing);
    });

    testWidgets('reads as a rise when the score went up', (tester) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score(overallScore: 62, previousMonthScore: 54)),
      );
      await _settleRing(tester);

      expect(find.textContaining('+8 vs last month'), findsOneWidget);
    });

    testWidgets('reads as a fall when the score went down', (tester) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score(overallScore: 62, previousMonthScore: 70)),
      );
      await _settleRing(tester);

      expect(find.textContaining('-8 vs last month'), findsOneWidget);
    });

    testWidgets('says so plainly when nothing moved', (tester) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score(overallScore: 62, previousMonthScore: 62)),
      );
      await _settleRing(tester);

      expect(
        find.text('Updated Dec 18  ·  No change vs last month'),
        findsOneWidget,
      );
    });
  });

  group('the lender referral', () {
    testWidgets('is not offered below the threshold', (tester) async {
      await _pump(tester, CreditScoreLoaded(_score(overallScore: 69)));
      await _settleRing(tester);

      expect(find.text('Connect Me With a Lender'), findsNothing);
    });

    testWidgets('is offered at the threshold', (tester) async {
      await _pump(tester, CreditScoreLoaded(_score(overallScore: 70)));
      await _settleRing(tester);
      await _scrollTo(tester, find.text('Connect Me With a Lender'));

      expect(find.text('Connect Me With a Lender'), findsOneWidget);
    });

    testWidgets('cannot be asked for twice', (tester) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score(overallScore: 82), referralSubmitted: true),
      );
      await _settleRing(tester);
      await _scrollTo(tester, find.text('Request Sent'));

      final button = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Request Sent'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('shares nothing until the consent box is ticked', (
      tester,
    ) async {
      final bloc = await _pump(
        tester,
        CreditScoreLoaded(_score(overallScore: 82)),
      );
      await _settleRing(tester);
      await _scrollTo(tester, find.text('Connect Me With a Lender'));

      // The sheet is a route: before this screen handed the bloc across, this
      // tap threw ProviderNotFoundException instead of opening anything.
      await tester.tap(find.text('Connect Me With a Lender'));
      await tester.pumpAndSettle();
      expect(find.text('Connect with a lending partner?'), findsOneWidget);

      // Opening the sheet is not consent.
      verifyNever(() => bloc.add(const SubmitLenderReferral()));
      await tester.tap(find.text('Confirm & Connect Me'));
      await tester.pump();
      verifyNever(() => bloc.add(const SubmitLenderReferral()));

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm & Connect Me'));
      await tester.pump();
      verify(() => bloc.add(const SubmitLenderReferral())).called(1);
    });
  });

  group('the awkward sizes', () {
    testWidgets('a scored month on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score(overallScore: 82)),
        size: smallPhone,
        textScale: 2.0,
      );
      await _settleRing(tester);

      expectNoOverflow(tester);
    });

    testWidgets('the still-learning state on a small phone at a 2x font', (
      tester,
    ) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score(hasEnoughData: false, factors: const [])),
        size: smallPhone,
        textScale: 2.0,
      );

      expect(find.text('Your Credit Score is still learning'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('a failure on a small phone at a 2x font', (tester) async {
      await _pump(
        tester,
        const CreditScoreError(NetworkFailure()),
        size: smallPhone,
        textScale: 2.0,
      );

      expect(find.text('Retry'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('a scored month in light mode', (tester) async {
      await _pump(
        tester,
        CreditScoreLoaded(_score()),
        brightness: Brightness.light,
      );
      await _settleRing(tester);

      expect(find.byType(HealthScoreRing), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('a scored month on a tablet', (tester) async {
      await _pump(tester, CreditScoreLoaded(_score()), size: tablet);
      await _settleRing(tester);

      expect(find.byType(HealthScoreRing), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
