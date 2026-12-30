// Audit reference: AUDIT_REPORT.md — H16 (two things this screen stated
// about the person's record that were not read from it), M9 and H8.
//
// Regression guards for what it used to show: a fixed 'GOLD TIER' next to
// every point total, contradicting the Onyx screen one tap away; a trend
// chart capped at five so a better month read as five; and a vault card that
// was a bare GestureDetector, with no ripple and nothing announcing it as a
// button.
import 'package:bloc_test/bloc_test.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/penny_challenge.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/copilot/copilot_bloc.dart';
import 'package:penny/presentation/bloc/copilot/copilot_event.dart';
import 'package:penny/presentation/bloc/copilot/copilot_state.dart';
import 'package:penny/presentation/pages/copilot/widgets/challenge_analytics_view.dart';
import 'package:penny/presentation/pages/copilot/widgets/onyx_vault_card.dart';

import '../../../support/pump_screen.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState>
    implements AuthBloc {}

class _MockCopilotBloc extends MockBloc<CopilotEvent, CopilotState>
    implements CopilotBloc {}

PennyChallenge challenge({
  required String id,
  required DateTime weekStart,
  bool isCompleted = false,
  bool isAccepted = false,
  String title = 'Skip one takeaway',
}) => PennyChallenge(
  id: id,
  title: title,
  description: 'Cook at home instead.',
  weekStart: weekStart,
  isAccepted: isAccepted,
  isCompleted: isCompleted,
);

void main() {
  late _MockAuthBloc auth;
  late _MockCopilotBloc copilot;
  late int vaultTaps;

  setUp(() {
    auth = _MockAuthBloc();
    copilot = _MockCopilotBloc();
    vaultTaps = 0;
  });

  void signedIn({int points = 0}) {
    whenListen(
      auth,
      const Stream<AuthState>.empty(),
      initialState: AuthState.authenticated(
        UserEntity(id: 'u1', email: 'a@b.c', onyxPoints: points),
      ),
    );
  }

  void loaded(List<PennyChallenge> challenges) {
    whenListen(
      copilot,
      const Stream<CopilotState>.empty(),
      initialState: CopilotLoaded(healthScore: 70, challenges: challenges),
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: auth),
          BlocProvider<CopilotBloc>.value(value: copilot),
        ],
        child: ChallengeAnalyticsView(onOpenVault: () => vaultTaps++),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
    );
    await tester.pump();
  }

  group('the Onyx vault card', () {
    testWidgets('does not call every account GOLD TIER', (tester) async {
      signedIn(points: 120);
      loaded(const []);

      await pump(tester);

      expect(find.text('GOLD TIER'), findsNothing);
      // The rank the Onyx screen computes from the same total.
      expect(find.text('STRATEGIST'), findsOneWidget);
      expect(find.text('120'), findsOneWidget);
      expect(find.text('380 more to level 2'), findsOneWidget);
    });

    testWidgets('names the rank a big total has earned', (tester) async {
      signedIn(points: 5000);
      loaded(const []);

      await pump(tester);

      expect(find.text('FINANCIAL LEGEND'), findsOneWidget);
      expect(find.text('STRATEGIST'), findsNothing);
    });

    testWidgets('is a button a screen reader can find', (tester) async {
      signedIn(points: 10);
      loaded(const []);
      final semantics = tester.ensureSemantics();

      await pump(tester);

      expect(
        find.descendant(
          of: find.byType(OnyxVaultCard),
          matching: find.byType(InkWell),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(
              find.descendant(
                of: find.byType(OnyxVaultCard),
                matching: find.byType(InkWell),
              ),
            )
            .flagsCollection
            .isButton,
        isTrue,
      );
      semantics.dispose();
    });

    testWidgets('opens the vault when tapped', (tester) async {
      signedIn(points: 10);
      loaded(const []);

      await pump(tester);
      expect(vaultTaps, 0);

      await tester.tap(find.byType(OnyxVaultCard));
      await tester.pump();

      expect(vaultTaps, 1);
    });
  });

  group('the completion trend', () {
    testWidgets('lets a bar rise above five', (tester) async {
      signedIn();
      loaded([
        for (var i = 0; i < 7; i++)
          challenge(
            id: 'c$i',
            weekStart: DateTime(2026, 12, 1 + i),
            isCompleted: true,
          ),
      ]);

      await pump(tester);

      final chart = tester.widget<BarChart>(find.byType(BarChart));
      expect(chart.data.maxY, greaterThanOrEqualTo(7));
      final tallest = chart.data.barGroups
          .expand((g) => g.barRods)
          .map((r) => r.toY)
          .reduce((a, b) => a > b ? a : b);
      expect(tallest, 7);
      expect(tallest, lessThanOrEqualTo(chart.data.maxY));
    });

    testWidgets('keeps a quiet month from filling the chart', (tester) async {
      signedIn();
      loaded([challenge(id: 'c1', weekStart: DateTime(2026, 12, 1))]);

      await pump(tester);

      final chart = tester.widget<BarChart>(find.byType(BarChart));
      expect(chart.data.maxY, 4);
    });

    testWidgets('reads the trend out for a screen reader', (tester) async {
      signedIn();
      loaded(const []);
      final semantics = tester.ensureSemantics();

      await pump(tester);

      expect(
        find.bySemanticsLabel(RegExp('no challenges in the last 4 months')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('the rest of the screen', () {
    testWidgets('waits on a spinner before the data is in', (tester) async {
      signedIn();
      whenListen(
        copilot,
        const Stream<CopilotState>.empty(),
        initialState: CopilotLoading(),
      );

      await pump(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(OnyxVaultCard), findsNothing);
    });

    testWidgets('counts the challenges and the share finished', (tester) async {
      signedIn();
      loaded([
        challenge(id: 'a', weekStart: DateTime(2026, 12, 1), isCompleted: true),
        challenge(id: 'b', weekStart: DateTime(2026, 12, 8)),
        challenge(id: 'c', weekStart: DateTime(2026, 11, 3), isAccepted: true),
        challenge(id: 'd', weekStart: DateTime(2026, 11, 10)),
      ]);

      await pump(tester);

      expect(find.text('4'), findsOneWidget); // total
      expect(find.text('1'), findsOneWidget); // completed
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('4 items'), findsOneWidget);
    });

    testWidgets('says "1 item", not "1 items"', (tester) async {
      signedIn();
      loaded([challenge(id: 'a', weekStart: DateTime(2026, 12, 1))]);

      await pump(tester);

      expect(find.text('1 item'), findsOneWidget);
    });

    testWidgets('says so when there is nothing to look back on', (
      tester,
    ) async {
      signedIn();
      loaded(const []);

      await pump(tester);

      expect(find.text('No challenges yet.'), findsOneWidget);
      expect(find.text('0 items'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
    });

    testWidgets('marks a finished and an active challenge', (tester) async {
      signedIn();
      loaded([
        challenge(
          id: 'a',
          title: 'No coffee runs',
          weekStart: DateTime(2026, 12, 1),
          isCompleted: true,
        ),
        challenge(
          id: 'b',
          title: 'Cook twice',
          weekStart: DateTime(2026, 12, 8),
          isAccepted: true,
        ),
      ]);

      // Tall enough that both rows of the lazy list are built.
      await pump(tester, size: const Size(390, 1600));

      expect(find.text('No coffee runs'), findsOneWidget);
      expect(find.text('DONE'), findsOneWidget);
      expect(find.text('ACTIVE'), findsOneWidget);
    });

    testWidgets('fits a small phone at twice the font size', (tester) async {
      signedIn(points: 12850);
      loaded([
        challenge(
          id: 'a',
          title: 'Put aside a tenth of everything that comes in',
          weekStart: DateTime(2026, 12, 1),
          isCompleted: true,
        ),
      ]);

      await pump(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode too', (tester) async {
      signedIn(points: 300);
      loaded([challenge(id: 'a', weekStart: DateTime(2026, 12, 1))]);

      await pump(tester, brightness: Brightness.light);

      expectNoOverflow(tester);
    });
  });
}
