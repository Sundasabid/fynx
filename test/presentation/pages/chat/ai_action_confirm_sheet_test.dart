import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/ai_action.dart';
import 'package:penny/presentation/pages/chat/widgets/ai_action_confirm_sheet.dart';

/// Opens the sheet from a tappable button and records what it resolved to.
Future<void> _pumpHost(
  WidgetTester tester,
  AiAction action,
  void Function(bool) onResult,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              onResult(await showAiActionConfirmSheet(context, action));
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  const addExpense = AddTransactionAction(
    amountMinor: 125050,
    category: 'Dining',
    isIncome: false,
    merchant: 'Cafe Zouk',
  );

  testWidgets('shows exactly what will change before anything runs', (
    tester,
  ) async {
    await _pumpHost(tester, addExpense, (_) {});

    expect(find.text('Log this expense?'), findsOneWidget);
    expect(find.text('1,250.50'), findsOneWidget);
    expect(find.text('Dining'), findsOneWidget);
    expect(find.text('Cafe Zouk'), findsOneWidget);
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('confirming resolves true', (tester) async {
    bool? result;
    await _pumpHost(tester, addExpense, (value) => result = value);

    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });

  testWidgets('cancelling resolves false', (tester) async {
    bool? result;
    await _pumpHost(tester, addExpense, (value) => result = value);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(result, isFalse);
  });

  testWidgets('dismissing without answering resolves false, not true', (
    tester,
  ) async {
    // The important one: an unanswered prompt must never count as approval.
    bool? result;
    await _pumpHost(tester, addExpense, (value) => result = value);

    // Tap the scrim above the sheet to dismiss it.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(result, isFalse);
  });

  testWidgets('a delete is labelled as the destructive change it is', (
    tester,
  ) async {
    const delete = DeleteTransactionAction(
      transactionId: 'tx-1',
      merchant: 'Shell',
      amountMinor: 420000,
      isIncome: false,
    );

    await _pumpHost(tester, delete, (_) {});

    expect(find.text('Delete this transaction?'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
  });

  testWidgets('an income rewrite names the new figure', (tester) async {
    await _pumpHost(
      tester,
      const UpdateIncomeAction(monthlyIncomeMinor: 18500000),
      (_) {},
    );

    expect(find.text('Update your monthly income?'), findsOneWidget);
    expect(find.text('185,000.00'), findsOneWidget);
  });
}
