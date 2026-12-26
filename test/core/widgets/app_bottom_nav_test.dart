import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/widgets/bottom_navigation/app_bottom_nav.dart';

void main() {
  testWidgets('bottom nav shows Messages (forwarded SMS) instead of Insights', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(currentIndex: 0, onTap: (_) {}),
        ),
      ),
    );

    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Insights'), findsNothing);
    expect(find.byIcon(Icons.sms_outlined), findsOneWidget);

    // Unchanged tabs still present.
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Receipts'), findsOneWidget);
    expect(find.text('Co-Pilot'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
