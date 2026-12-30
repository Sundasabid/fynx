// Audit reference: AUDIT_REPORT.md — H22 (a form that refused itself with one
// vague word, popped before it knew whether the save worked, and wrote to its
// own state from `build`), M9 and H8.
//
// Guards for what it used to do: "Please enter valid details!" was the whole
// of the feedback for a blank name, a blank amount and an amount of nothing;
// `Navigator.pop` fired the instant the event was dispatched, so a save that
// failed left no subscription and said nothing; and the date row and the
// save button were bare GestureDetectors.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/entities/subscription.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/bloc/subscription/subscription_bloc.dart';
import 'package:penny/presentation/bloc/subscription/subscription_event.dart';
import 'package:penny/presentation/bloc/subscription/subscription_state.dart';
import 'package:penny/presentation/pages/subscriptions/add_subscription_page.dart';
import 'package:penny/presentation/pages/subscriptions/widgets/activate_radar_button.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _SubscriptionBloc extends MockBloc<SubscriptionEvent, SubscriptionState>
    implements SubscriptionBloc {}

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

class _Observer extends Mock implements NavigatorObserver {}

CategoryEntity _category(String name) => CategoryEntity(
  id: name,
  name: name,
  iconCodePoint: '0xe586',
  colorHex: '0xFF4CAF50',
  type: CategoryType.expense,
);

void main() {
  late _SubscriptionBloc subscriptions;
  late StreamController<SubscriptionState> states;

  const idle = SubscriptionState(
    isLoading: false,
    subscriptions: [],
    actionSuccess: false,
  );

  setUpAll(() {
    registerFallbackValue(
      MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
    );
    registerFallbackValue(LoadSubscriptionsRequested());
  });

  setUp(() {
    subscriptions = _SubscriptionBloc();
    states = StreamController<SubscriptionState>.broadcast();
    whenListen(subscriptions, states.stream, initialState: idle);
  });

  tearDown(() async {
    await states.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    List<String> categories = const ['Entertainment', 'Utilities'],
    String currency = 'PKR',
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
    NavigatorObserver? observer,
  }) async {
    final categoryBloc = _CategoryBloc();
    whenListen(
      categoryBloc,
      const Stream<CategoryState>.empty(),
      initialState: CategoryState(
        status: CategoryStatus.loaded,
        categories: categories.map(_category).toList(),
      ),
    );
    addTearDown(categoryBloc.close);

    final auth = signedInAccount(currency: currency);
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<SubscriptionBloc>.value(value: subscriptions),
          BlocProvider<CategoryBloc>.value(value: categoryBloc),
        ],
        child: const AddSubscriptionPage(),
      ),
      aboveNavigator: (app) =>
          BlocProvider<AuthBloc>.value(value: auth, child: app),
      textScale: textScale,
      size: size,
      brightness: brightness,
      observer: observer,
      disableAnimations: true,
    );
    await tester.pump();
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(
      find.ancestor(of: find.text(label), matching: find.byType(TextFormField)),
      text,
    );
    await tester.pump();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(ActivateRadarButton));
    await tester.pump();
    await tester.tap(find.byType(ActivateRadarButton), warnIfMissed: false);
    await tester.pump();
  }

  /// The subscriptions the page asked the bloc to add.
  List<SubscriptionEntity> saved() =>
      verify(() => subscriptions.add(captureAny())).captured
          .whereType<AddSubscriptionRequested>()
          .map((event) => event.subscription)
          .toList();

  void expectNothingSaved() => verifyNever(() => subscriptions.add(any()));

  group('refusing a form', () {
    testWidgets('an empty form says what is missing, field by field', (
      tester,
    ) async {
      await pump(tester);

      await tapSave(tester);

      expect(find.text('An amount is required.'), findsOneWidget);
      expect(find.text('A service name is required.'), findsOneWidget);
      expectNothingSaved();
    });

    testWidgets('an amount of nothing is refused, not saved as zero', (
      tester,
    ) async {
      await pump(tester);

      await type(tester, '0.00', '0');
      await type(tester, 'e.g., Netflix, Spotify', 'Netflix');
      await tapSave(tester);

      expect(find.text('An amount must be more than zero.'), findsOneWidget);
      expectNothingSaved();
    });

    testWidgets('a name of two spaces is refused', (tester) async {
      await pump(tester);

      await type(tester, '0.00', '1150');
      await type(tester, 'e.g., Netflix, Spotify', '  ');
      await tapSave(tester);

      expect(find.text('A service name is required.'), findsOneWidget);
      expectNothingSaved();
    });
  });

  group('saving', () {
    testWidgets('sends the amount in minor units and the trimmed name', (
      tester,
    ) async {
      await pump(tester);

      await type(tester, '0.00', '1150.50');
      await type(tester, 'e.g., Netflix, Spotify', '  Netflix  ');
      await tapSave(tester);

      final sub = saved().single;
      expect(sub.amountMinor, 115050);
      expect(sub.name, 'Netflix');
      expect(sub.cycle, BillingCycle.monthly);
      expect(sub.category, 'Entertainment');
      expect(sub.id, isNotEmpty);
    });

    testWidgets('two quick taps save one subscription, not two', (
      tester,
    ) async {
      await pump(tester);

      await type(tester, '0.00', '1150');
      await type(tester, 'e.g., Netflix, Spotify', 'Netflix');
      await tapSave(tester);
      await tapSave(tester);

      expect(saved(), hasLength(1));
    });

    testWidgets('the button holds and spins while the save is in flight', (
      tester,
    ) async {
      await pump(tester);

      await type(tester, '0.00', '1150');
      await type(tester, 'e.g., Netflix, Spotify', 'Netflix');
      expect(find.text('ACTIVATE RADAR'), findsOneWidget);

      await tapSave(tester);

      expect(find.text('ACTIVATE RADAR'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('a failed save is said, and the button comes back', (
      tester,
    ) async {
      await pump(tester);

      await type(tester, '0.00', '1150');
      await type(tester, 'e.g., Netflix, Spotify', 'Netflix');
      await tapSave(tester);

      states.add(
        idle.copyWith(failure: const NetworkFailure(), actionSuccess: false),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      expect(find.text('ACTIVATE RADAR'), findsOneWidget);
    });

    testWidgets('a save that worked closes the form', (tester) async {
      final observer = _Observer();
      await pump(tester, observer: observer);

      await type(tester, '0.00', '1150');
      await type(tester, 'e.g., Netflix, Spotify', 'Netflix');
      await tapSave(tester);

      states.add(idle.copyWith(actionSuccess: true));
      await tester.pump();
      await tester.pump();

      verify(() => observer.didPop(any(), any())).called(1);
    });
  });

  group('the form', () {
    testWidgets('shows the account currency, not a hardcoded one', (
      tester,
    ) async {
      await pump(tester, currency: 'USD');

      expect(find.text(r'$ '), findsOneWidget);
    });

    testWidgets('falls back to a category when the account has none', (
      tester,
    ) async {
      await pump(tester, categories: const []);

      await type(tester, '0.00', '1150');
      await type(tester, 'e.g., Netflix, Spotify', 'Netflix');
      await tapSave(tester);

      expect(saved().single.category, 'Utilities');
    });

    testWidgets('the due date row is a button a screen reader can read', (
      tester,
    ) async {
      await pump(tester);
      final handle = tester.ensureSemantics();

      final node = tester.getSemantics(find.text('NEXT DUE DATE'));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.label, contains('Next due date'));

      handle.dispose();
    });

    testWidgets('the due date row opens the picker', (tester) async {
      await pump(tester);

      await tester.tap(find.text('NEXT DUE DATE'));
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsOneWidget);
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(tester, textScale: 2.0, size: smallPhone);
      await tester.pump();

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      await pump(tester, brightness: Brightness.light);
      await tester.pump();

      expectNoOverflow(tester);
    });

    testWidgets('fits with a field error showing', (tester) async {
      await pump(tester, textScale: 2.0, size: smallPhone);

      await tapSave(tester);

      expectNoOverflow(tester);
    });
  });
}
