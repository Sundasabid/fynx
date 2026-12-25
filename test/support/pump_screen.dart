import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/config/themes/app_theme.dart';

/// The one place a widget test builds a screen (audit H8).
///
/// Screens read their blocs from the tree with `context.read` / `watch`, so a
/// caller passes the screen already wrapped in its providers. Everything else
/// here exists so the cases CLAUDE.md §12 asks for are one argument rather
/// than a block of setup: dark mode, a large system font and a small phone.
///
/// The real [AppTheme] is used on purpose. A test against a default
/// [ThemeData] would pass while the app's own theme overflowed.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.dark,

  /// The system font scale. 1.0 is the default; 2.0 is roughly the largest
  /// Android and iOS offer.
  double textScale = 1.0,

  /// Logical pixels. The default is a mid-size phone; pass [smallPhone] or
  /// [tablet] for the edges.
  Size size = phone,
  NavigatorObserver? observer,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme,
      navigatorObservers: [if (observer != null) observer],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: screen,
    ),
  );
}

/// A small phone — a Galaxy A-series or an iPhone SE.
const Size smallPhone = Size(320, 568);

/// The default: a mid-size phone.
const Size phone = Size(390, 844);

/// A 10-inch tablet in portrait.
const Size tablet = Size(834, 1194);

/// Fails the test if the screen overflowed while it was built.
///
/// Flutter reports an overflow through [FlutterError.onError], which the test
/// binding records rather than rethrowing, so a screen can overflow and the
/// test still pass. This asserts on it, and re-raises anything else it finds
/// instead of swallowing it.
void expectNoOverflow(WidgetTester tester) {
  final problems = <String>[];
  for (var error = tester.takeException(); error != null;) {
    problems.add(error.toString());
    error = tester.takeException();
  }

  final overflows = problems.where((p) => p.contains('overflowed')).toList();
  expect(
    overflows,
    isEmpty,
    reason: 'the screen overflowed:\n${overflows.join('\n')}',
  );

  final others = problems.where((p) => !p.contains('overflowed'));
  if (others.isNotEmpty) fail(others.join('\n'));
}
