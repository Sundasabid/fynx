import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/widgets/layout/bounded_content.dart';

void main() {
  /// Pumped without `pumpScreen`, which wraps everything in a
  /// [BoundedContent] of its own — two of them would make the assertions here
  /// say nothing.
  Future<void> pumpAt(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: BoundedContent(
          child: Scaffold(body: SizedBox.expand(child: Text('body'))),
        ),
      ),
    );
  }

  testWidgets('does nothing on a phone', (tester) async {
    await pumpAt(tester, const Size(390, 844));

    // The child fills the window, exactly as it would without the wrapper:
    // full width, flush to the left edge, no margins.
    final scaffold = tester.getRect(find.byType(Scaffold));
    expect(scaffold.width, 390);
    expect(scaffold.left, 0);
  });

  testWidgets('does nothing at exactly the bound', (tester) async {
    await pumpAt(tester, const Size(600, 900));

    expect(tester.getSize(find.byType(Scaffold)).width, 600);
  });

  testWidgets('bounds and centres on a tablet', (tester) async {
    await pumpAt(tester, const Size(834, 1194));

    final scaffold = tester.getRect(find.byType(Scaffold));
    expect(scaffold.width, 600);
    // Centred: the margin is the same either side.
    expect(scaffold.left, (834 - 600) / 2);
    expect(scaffold.right, 834 - (834 - 600) / 2);
  });

  testWidgets('still bounds a very wide window', (tester) async {
    await pumpAt(tester, const Size(1600, 1000));

    expect(tester.getSize(find.byType(Scaffold)).width, 600);
  });

  testWidgets('takes the bound it is given', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1000, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: BoundedContent(
          maxWidth: 420,
          child: Scaffold(body: SizedBox.expand(child: Text('body'))),
        ),
      ),
    );

    expect(tester.getSize(find.byType(Scaffold)).width, 420);
  });
}
