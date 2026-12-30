// Audit reference: AUDIT_REPORT.md — H32, M9 and H8.
//
// The card used to state two different month-end figures: the badge showed the
// co-pilot's projection while the grey line was drawn from a daily average
// worked out inside the widget. These pin the one figure, and the fact that a
// line chart now says something to a screen reader.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/pages/copilot/widgets/forecast_chart.dart';
import 'package:penny/presentation/pages/copilot/widgets/forecast_chart_parts.dart';
import 'package:penny/presentation/pages/copilot/widgets/forecast_line_chart.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

void main() {
  Future<void> pumpChart(
    WidgetTester tester, {
    required List<int> daily,
    int projectedMonthEndMinor = 0,
    String currency = 'PKR',
    double textScale = 1.0,
    Size size = phone,
  }) async {
    final auth = signedInAccount(currency: currency);
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      BlocProvider<AuthBloc>.value(
        value: auth,
        child: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ForecastChart(
                actualDailySpendMinor: daily,
                projectedMonthEndMinor: projectedMonthEndMinor,
              ),
            ),
          ),
        ),
      ),
      textScale: textScale,
      size: size,
    );
  }

  group('too little to forecast', () {
    testWidgets('says so instead of drawing an empty chart', (tester) async {
      await pumpChart(tester, daily: const [100, 100]);

      expect(find.byType(ForecastEmpty), findsOneWidget);
      expect(find.text('Not enough data for a forecast yet.'), findsOneWidget);
      expect(find.byType(ForecastLineChart), findsNothing);
    });
  });

  group('with a month under way', () {
    testWidgets('states the month-end estimate in the account currency', (
      tester,
    ) async {
      await pumpChart(
        tester,
        daily: List<int>.filled(10, 100000),
        projectedMonthEndMinor: 3100000,
        currency: 'USD',
      );

      expect(find.textContaining(r'Est. $'), findsOneWidget);
      expect(find.byType(ForecastLineChart), findsOneWidget);
    });

    testWidgets('the note states the same figure as the badge', (tester) async {
      await pumpChart(
        tester,
        daily: List<int>.filled(10, 100000),
        projectedMonthEndMinor: 3100000,
      );

      final note = tester.widget<ForecastNote>(find.byType(ForecastNote)).text;
      final badge = tester.widget<ForecastHeader>(find.byType(ForecastHeader));

      expect(badge.estimate, isNotNull);
      expect(note, contains(badge.estimate!));
      expect(note, startsWith('Based on your recent habits'));
    });

    testWidgets('promises no figure when there is no projection', (
      tester,
    ) async {
      await pumpChart(tester, daily: List<int>.filled(10, 100000));

      expect(
        tester.widget<ForecastHeader>(find.byType(ForecastHeader)).estimate,
        isNull,
      );
      expect(
        tester.widget<ForecastNote>(find.byType(ForecastNote)).text,
        'Fynx needs a few more transactions to build a reliable spending '
        'forecast.',
      );
    });

    testWidgets('reads its figures out to a screen reader', (tester) async {
      await pumpChart(
        tester,
        daily: List<int>.filled(10, 100000),
        projectedMonthEndMinor: 3100000,
      );

      final label = tester.getSemantics(find.byType(ForecastLineChart)).label;

      expect(label, startsWith('Spending forecast.'));
      expect(label, contains('10 days so far this month'));
      expect(label, contains('On track for'));
    });
  });

  group('layout', () {
    testWidgets('holds at a 2x system font on a small phone', (tester) async {
      await pumpChart(
        tester,
        daily: List<int>.filled(10, 100000),
        projectedMonthEndMinor: 3100000,
        textScale: 2.0,
        size: smallPhone,
      );

      expect(find.byType(ForecastLineChart), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('renders in light mode', (tester) async {
      await pumpChart(
        tester,
        daily: List<int>.filled(10, 100000),
        projectedMonthEndMinor: 3100000,
      );

      expect(find.byType(ForecastCard), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
