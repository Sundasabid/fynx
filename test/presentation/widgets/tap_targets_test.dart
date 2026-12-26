import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/widgets/transaction_item.dart';
import 'package:penny/domain/entities/insight.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/pages/insights/widgets/insight_card.dart';

import '../../support/pump_screen.dart';

class _AuthBloc extends Mock implements AuthBloc {}

/// The small controls audit M12 named, checked by tapping them where a finger
/// would land rather than dead centre.
///
/// `MaterialTapTargetSize.padded` is what makes these work: it wraps a button
/// in a hit area of at least 48x48 without painting anything extra. That it
/// does so is not visible in the widget tree — the painted box is still 28
/// logical pixels wide — so the only honest check is whether a tap 20 pixels
/// off centre reaches the callback.
void main() {
  group('the insight card dismiss cross', () {
    final insight = InsightEntity(
      id: 'i1',
      title: 'You spent more on food',
      description: 'Up 20% on last month.',
      type: InsightType.trend,
      impact: InsightImpact.neutral,
      createdAt: DateTime(2026, 12, 1),
      priority: InsightPriority.medium,
      actionType: InsightActionType.none,
    );

    testWidgets('is named for a screen reader', (tester) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: InsightCard(insight: insight, onDismiss: () {}),
        ),
      );

      expect(find.byTooltip('Dismiss this insight'), findsOneWidget);
    });

    testWidgets('answers a tap 20 pixels off its painted centre', (
      tester,
    ) async {
      var dismissed = 0;
      await pumpScreen(
        tester,
        Scaffold(
          body: InsightCard(insight: insight, onDismiss: () => dismissed++),
        ),
      );

      final centre = tester.getCenter(find.byTooltip('Dismiss this insight'));
      // Outside the 28-pixel chip, inside the 48-pixel target.
      await tester.tapAt(centre + const Offset(20, 20));
      await tester.pump();

      expect(dismissed, 1);
    });
  });

  group("a transaction row's delete button", () {
    late _AuthBloc auth;

    final tx = TransactionEntity(
      id: 't1',
      merchant: 'Imtiaz',
      category: 'Food',
      amountMinor: 125000,
      dateTime: DateTime(2026, 12, 20),
      paymentMethod: 'Cash',
      source: TransactionSource.manual,
      isIncome: false,
    );

    setUp(() {
      auth = _AuthBloc();
      when(
        () => auth.state,
      ).thenReturn(const AuthState.authenticated(UserEntity.empty));
      when(() => auth.stream).thenAnswer((_) => const Stream.empty());
    });

    Widget subject(VoidCallback onDelete) => BlocProvider<AuthBloc>.value(
      value: auth,
      child: Scaffold(
        body: TransactionItem(tx: tx, onDelete: onDelete),
      ),
    );

    testWidgets('is named for a screen reader', (tester) async {
      await pumpScreen(tester, subject(() {}));

      expect(find.byTooltip('Delete this transaction'), findsOneWidget);
    });

    testWidgets('answers a tap 20 pixels off its 18-pixel icon', (
      tester,
    ) async {
      var deleted = 0;
      await pumpScreen(tester, subject(() => deleted++));

      final centre = tester.getCenter(
        find.byTooltip('Delete this transaction'),
      );
      await tester.tapAt(centre + const Offset(0, 20));
      await tester.pump();

      expect(deleted, 1);
    });
  });
}
