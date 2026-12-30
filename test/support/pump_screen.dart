import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/config/themes/app_theme.dart';
import 'package:penny/core/widgets/layout/bounded_content.dart';

/// Framework errors raised while the current screen was built.
///
/// [WidgetTester.takeException] hands back the exception alone, which for an
/// overflow is the useless half: "A RenderFlex overflowed by 200 pixels" and
/// not a word about which one. The details carry the creator chain, so they
/// are kept here and read by [expectNoOverflow].
final List<FlutterErrorDetails> _recordedErrors = <FlutterErrorDetails>[];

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

  /// Whether the system has asked for no animation, as "Remove animations"
  /// in Android's accessibility settings and "Reduce Motion" on iOS do.
  ///
  /// A widget that repeats an animation must stop when this is on, and a test
  /// that pumps it cannot find out any other way: `pumpAndSettle` never
  /// returns while something is still repeating.
  bool disableAnimations = false,
  NavigatorObserver? observer,

  /// Wraps the whole MaterialApp, so whatever it provides is above the
  /// Navigator.
  ///
  /// main.dart provides every global bloc above MaterialApp.router, which is
  /// what lets a dialog or a bottom sheet — pushed as a route, and so built
  /// under the Navigator rather than under the screen — read them. A test
  /// that wraps only [screen] puts the providers below the Navigator, and a
  /// sheet that reads a bloc throws ProviderNotFoundException. Pass the
  /// global providers here and the page-scoped ones around [screen].
  Widget Function(Widget app)? aboveNavigator,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    _recordedErrors.add(details);
    // The binding's own handler still runs, so takeException keeps working.
    previousOnError?.call(details);
  };
  addTearDown(() {
    FlutterError.onError = previousOnError;
    _recordedErrors.clear();
  });

  final app = MaterialApp(
    // The app sets this false too. Left on, Flutter's own debug ribbon is a
    // second `Banner` in the tree, which a test about the flavor ribbon
    // cannot tell from the one it is looking for.
    debugShowCheckedModeBanner: false,
    theme: brightness == Brightness.dark
        ? AppTheme.darkTheme
        : AppTheme.lightTheme,
    navigatorObservers: [if (observer != null) observer],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      // The same wrapper the app puts over every route, for the same reason
      // the real AppTheme is used here: a test against a bare tree would
      // pass while the app stretched the screen across a tablet. A no-op at
      // phone widths.
      child: BoundedContent(child: child!),
    ),
    home: screen,
  );

  await tester.pumpWidget(aboveNavigator == null ? app : aboveNavigator(app));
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
  // Drained whatever the verdict, so one screen's errors are not reported
  // against the next test in the file.
  while (tester.takeException() != null) {}

  final problems = _recordedErrors.map(_describe).toList();
  _recordedErrors.clear();

  final overflows = problems.where((p) => p.contains('overflowed')).toList();
  if (overflows.isNotEmpty) {
    fail('the screen overflowed:\n\n${overflows.join('\n\n')}');
  }

  if (problems.isNotEmpty) fail(problems.join('\n\n'));
}

/// One error as a line that names the widget, not just the symptom.
String _describe(FlutterErrorDetails details) {
  final buffer = StringBuffer(details.exceptionAsString());

  // The creator chain lives in the information collector — the same text
  // Flutter prints as "The relevant error-causing widget was". Only the lines
  // that name a widget or a file are kept; the rest is advice this harness
  // does not need to repeat.
  for (final node in details.informationCollector?.call() ?? const []) {
    final text = node.toString();
    // `debugCreator` is the useful one: the widget chain down to the render
    // object that overflowed.
    if (text.startsWith('debugCreator:')) {
      buffer.writeln();
      buffer.write('  $text');
    }
  }

  return buffer.toString();
}
