// The pieces Add Expense and Add Income now share, and the leak and the
// endless spinner that came with having two copies of them (audit M9).
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/widgets/forms/amount_sheet.dart';
import 'package:penny/core/widgets/forms/category_picker.dart';
import 'package:penny/core/widgets/forms/payment_method_tabs.dart';
import 'package:penny/core/widgets/forms/transaction_date_field.dart';

import '../../../support/pump_screen.dart';

void main() {
  group('how a transaction date reads', () {
    final today = DateTime(2026, 6, 20);

    test("today says so, and does not repeat the year", () {
      expect(
        transactionDateLabel(DateTime(2026, 6, 20), today: today),
        'Today, 20 Jun',
      );
    });

    test('another day this year gives the year anyway', () {
      expect(
        transactionDateLabel(DateTime(2026, 1, 4), today: today),
        '4 Jan 2026',
      );
    });

    test('the same day a year ago is not today', () {
      expect(
        transactionDateLabel(DateTime(2025, 6, 20), today: today),
        '20 Jun 2025',
      );
    });

    test('every month has a name', () {
      for (var month = 1; month <= 12; month++) {
        expect(
          transactionDateLabel(DateTime(2026, month, 15), today: today),
          isNot(contains('null')),
        );
      }
    });
  });

  group('the amount sheet', () {
    Future<int?> open(
      WidgetTester tester, {
      int initialMinor = 0,
      String? type,
      bool tapDone = true,
    }) async {
      int? result;
      await pumpScreen(
        tester,
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                result = await showAmountSheet(
                  context,
                  initialMinor: initialMinor,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      if (type != null) {
        await tester.enterText(find.byType(TextField), type);
        await tester.pump();
      }
      if (tapDone) {
        await tester.tap(find.widgetWithText(ElevatedButton, 'Done'));
        await tester.pumpAndSettle();
      }
      return result;
    }

    testWidgets('hands back minor units, not the digits typed', (tester) async {
      // 1,250 rupees is 125,000 paise. The app counts in minor units
      // everywhere, so this is the one place the conversion happens.
      expect(await open(tester, type: '1250'), 125000);
    });

    testWidgets('pre-fills whatever was entered before', (tester) async {
      await pumpScreen(
        tester,
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showAmountSheet(context, initialMinor: 50000),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Pre-filled with the paise, which the field now lets the user
      // edit: it was digits-only, so appending to "500.00" stripped
      // the point.
      expect(find.text('500.00'), findsOneWidget);
    });

    testWidgets('an empty amount says so and keeps the sheet open', (
      tester,
    ) async {
      await open(tester);

      expect(find.text('Enter a valid amount.'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Done'), findsOneWidget);
    });

    testWidgets('a zero is not an amount', (tester) async {
      await open(tester, type: '0');

      expect(find.text('Enter a valid amount.'), findsOneWidget);
    });

    testWidgets('Cancel hands back nothing at all', (tester) async {
      await pumpScreen(
        tester,
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                final value = await showAmountSheet(context, initialMinor: 0);
                expect(value, isNull);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Done'), findsNothing);
    });

    testWidgets('closes without leaving its controller behind', (tester) async {
      // A controller the sheet does not dispose is a leak per use, and the
      // two hand-rolled copies of this sheet each had one. The test binding
      // asserts on a controller that outlives its widget, so an undisposed
      // one fails here rather than quietly on a phone.
      await open(tester, type: '2500');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('the payment method tabs', () {
    testWidgets('offer the options they were given and report a tap', (
      tester,
    ) async {
      String? chosen;
      await pumpScreen(
        tester,
        Scaffold(
          body: PaymentMethodTabs(
            options: const ['Cash', 'Card', 'Online'],
            value: 'Card',
            onChanged: (value) => chosen = value,
          ),
        ),
      );

      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
      await tester.tap(find.text('Online'));
      expect(chosen, 'Online');
    });

    testWidgets('say which one is chosen, for a screen reader', (tester) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: PaymentMethodTabs(
            options: const ['Cash', 'Bank', 'Digital'],
            value: 'Bank',
            onChanged: (_) {},
          ),
        ),
      );

      expect(
        tester.getSemantics(find.text('Bank')).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(
        tester.getSemantics(find.text('Cash')).flagsCollection.isSelected,
        isNot(Tristate.isTrue),
      );
    });

    testWidgets('are a 48-high target', (tester) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: PaymentMethodTabs(
            options: const ['Cash', 'Card', 'Online'],
            value: 'Card',
            onChanged: (_) {},
          ),
        ),
      );

      final box = tester.getRect(
        find.ancestor(of: find.text('Cash'), matching: find.byType(InkWell)),
      );
      expect(box.height, greaterThanOrEqualTo(48));
    });

    testWidgets('do not overflow at a 2x font on a small phone', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: PaymentMethodTabs(
            options: const ['Cash', 'Bank', 'Digital'],
            value: 'Cash',
            onChanged: (_) {},
          ),
        ),
        textScale: 2.0,
        size: smallPhone,
      );

      expectNoOverflow(tester);
    });
  });

  group('the category picker', () {
    Future<void> pump(
      WidgetTester tester, {
      required List<String> names,
      required CategoryPickerStatus status,
      String? errorMessage,
      VoidCallback? onRetry,
      String? selected,
    }) => pumpScreen(
      tester,
      Scaffold(
        body: CategoryPicker(
          names: names,
          status: status,
          errorMessage: errorMessage,
          onRetry: onRetry,
          selected: selected,
          onChanged: (_) {},
        ),
      ),
    );

    testWidgets('while the read is in flight it says so', (tester) async {
      await pump(tester, names: const [], status: CategoryPickerStatus.loading);

      // What this replaced was a bare spinner that never stopped: an empty
      // list looked the same whether it was loading or had failed.
      expect(find.text('Loading your categories…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('a failed read offers a way to try again', (tester) async {
      var retried = false;
      await pump(
        tester,
        names: const [],
        status: CategoryPickerStatus.failed,
        errorMessage: 'No internet connection. Please try again.',
        onRetry: () => retried = true,
      );

      expect(
        find.text('No internet connection. Please try again.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });

    testWidgets('no categories at all is not a failure', (tester) async {
      await pump(tester, names: const [], status: CategoryPickerStatus.ready);

      expect(find.textContaining('Add a category first'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('a category that has since gone leaves the field empty', (
      tester,
    ) async {
      // DropdownButton asserts on a value that is not among its items, so a
      // category deleted on another device used to crash this screen.
      await pump(
        tester,
        names: const ['Groceries', 'Rent'],
        status: CategoryPickerStatus.ready,
        selected: 'Deleted category',
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Select a category'), findsOneWidget);
    });

    testWidgets('shows the chosen one', (tester) async {
      await pump(
        tester,
        names: const ['Groceries', 'Rent'],
        status: CategoryPickerStatus.ready,
        selected: 'Rent',
      );

      expect(find.text('Rent'), findsOneWidget);
      expect(find.text('Select a category'), findsNothing);
    });
  });
}
