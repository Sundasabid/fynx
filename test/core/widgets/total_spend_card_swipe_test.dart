import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/widgets/cards/total_spend_card.dart';

void main() {
  testWidgets('swiping the card left/right changes the displayed month', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TotalSpendCard(transactions: [], symbol: 'PKR'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final now = DateTime.now();
    final currentMonthLabel = _monthLabel(now);
    expect(find.textContaining(currentMonthLabel), findsOneWidget);

    // Swipe left (negative dx) -> next month.
    await tester.fling(find.byType(TotalSpendCard), const Offset(-300, 0), 800);
    await tester.pump(const Duration(milliseconds: 400));
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    expect(find.textContaining(_monthLabel(nextMonth)), findsOneWidget);

    // Swipe right (positive dx) twice -> back to current month, then previous.
    await tester.fling(find.byType(TotalSpendCard), const Offset(300, 0), 800);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining(currentMonthLabel), findsOneWidget);
  });
}

String _monthLabel(DateTime d) {
  const months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  return months[d.month - 1];
}
