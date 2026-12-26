import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/widgets/feedback/app_toast.dart';

void main() {
  testWidgets('AppToast.error shows the message and auto-dismisses', (
    tester,
  ) async {
    late BuildContext capturedContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            capturedContext = context;
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    AppToast.error(capturedContext, 'Something went wrong.');
    await tester.pump(); // insert overlay entry
    await tester.pump(const Duration(milliseconds: 350)); // slide-in animation

    expect(find.text('Something went wrong.'), findsOneWidget);
    expect(find.byIcon(Icons.error_rounded), findsOneWidget);

    // Default duration is 3s; after that plus the reverse animation it
    // should be gone.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Something went wrong.'), findsNothing);
  });

  testWidgets('tapping the toast dismisses it early', (tester) async {
    late BuildContext capturedContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            capturedContext = context;
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    AppToast.success(capturedContext, 'Saved!');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Saved!'), findsOneWidget);

    await tester.tap(find.text('Saved!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Saved!'), findsNothing);
  });
}
