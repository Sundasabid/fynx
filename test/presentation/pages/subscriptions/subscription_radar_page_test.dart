// The subscriptions screen in each of its four states (audit H8), and what
// marking a bill paid does to it (audit H37).
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/subscription.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/subscription/subscription_bloc.dart';
import 'package:penny/presentation/bloc/subscription/subscription_event.dart';
import 'package:penny/presentation/bloc/subscription/subscription_state.dart';
import 'package:penny/presentation/pages/subscriptions/subscription_radar_page.dart';
import 'package:penny/presentation/pages/subscriptions/widgets/subscription_due_row.dart';

import '../../../support/pump_screen.dart';

class _SubscriptionBloc extends MockBloc<SubscriptionEvent, SubscriptionState>
    implements SubscriptionBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Someone',
  currency: 'PKR',
);

SubscriptionEntity _sub(
  String name, {
  int amountMinor = 115000,
  BillingCycle cycle = BillingCycle.monthly,
  DateTime? nextDueDate,
}) => SubscriptionEntity(
  id: name,
  name: name,
  amountMinor: amountMinor,
  nextDueDate: nextDueDate ?? DateTime(2027, 1, 15),
  cycle: cycle,
  category: 'Entertainment',
);

/// A bill that falls due [days] from now, whenever the suite is run.
SubscriptionEntity _dueIn(int days, {String name = 'Netflix'}) {
  final now = DateTime.now();
  return _sub(
    name,
    nextDueDate: DateTime(now.year, now.month, now.day + days, 9),
  );
}

Future<_SubscriptionBloc> _pump(
  WidgetTester tester,
  SubscriptionState state, {
  double textScale = 1.0,
  Size size = phone,
  Stream<SubscriptionState>? states,
}) async {
  final subs = _SubscriptionBloc();
  whenListen(
    subs,
    states ?? const Stream<SubscriptionState>.empty(),
    initialState: state,
  );
  addTearDown(subs.close);

  final auth = _AuthBloc();
  whenListen(
    auth,
    const Stream<AuthState>.empty(),
    initialState: const AuthState.authenticated(_user),
  );
  addTearDown(auth.close);

  await pumpScreen(
    tester,
    MultiBlocProvider(
      providers: [
        BlocProvider<SubscriptionBloc>.value(value: subs),
        BlocProvider<AuthBloc>.value(value: auth),
      ],
      child: const SubscriptionRadarPage(),
    ),
    textScale: textScale,
    size: size,
  );
  return subs;
}

void main() {
  setUpAll(() => registerFallbackValue(LoadSubscriptionsRequested()));

  testWidgets('a first load shows a labelled spinner', (tester) async {
    await _pump(
      tester,
      const SubscriptionState(
        isLoading: true,
        subscriptions: [],
        actionSuccess: false,
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(CircularProgressIndicator)).label,
      contains('Loading subscriptions'),
    );
  });

  testWidgets('bills appear once the data is in', (tester) async {
    await _pump(
      tester,
      SubscriptionState(
        isLoading: false,
        subscriptions: [_sub('Netflix'), _sub('Spotify')],
        actionSuccess: false,
      ),
    );

    expect(find.text('Netflix'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('No subscriptions tracking!'), findsNothing);
  });

  testWidgets('an account with no bills gets the empty state', (tester) async {
    await _pump(tester, SubscriptionState.initial());

    expect(find.text('No subscriptions tracking!'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a failed load offers Retry, and Retry reloads', (tester) async {
    final bloc = await _pump(
      tester,
      const SubscriptionState(
        isLoading: false,
        subscriptions: [],
        failure: ServerFailure(),
        actionSuccess: false,
      ),
    );

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('No subscriptions tracking!'), findsNothing);
    // Nothing of the server's own wording reaches the screen (audit H2).
    expect(find.textContaining('500'), findsNothing);

    // initState already asked once; this consumes that call so the next
    // verify is about the tap alone.
    verify(
      () => bloc.add(any(that: isA<LoadSubscriptionsRequested>())),
    ).called(1);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    verify(
      () => bloc.add(any(that: isA<LoadSubscriptionsRequested>())),
    ).called(1);
  });

  testWidgets('a failed refresh keeps the bills already on screen', (
    tester,
  ) async {
    await _pump(
      tester,
      SubscriptionState(
        isLoading: false,
        subscriptions: [_sub('Netflix')],
        failure: const NetworkFailure(),
        actionSuccess: false,
      ),
    );

    expect(find.text('Netflix'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a small phone at a 2x font scrolls instead of overflowing', (
    tester,
  ) async {
    await _pump(
      tester,
      SubscriptionState.initial(),
      textScale: 2.0,
      size: smallPhone,
    );

    // At this size the summary header alone fills the viewport, so the
    // empty state is below the fold rather than clipped. Reaching it by
    // scrolling is the proof that the screen did not overflow.
    await tester.scrollUntilVisible(
      find.text('No subscriptions tracking!'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('No subscriptions tracking!'), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('a tablet is bounded rather than stretched', (tester) async {
    await _pump(tester, SubscriptionState.initial(), size: tablet);

    expect(find.text('No subscriptions tracking!'), findsOneWidget);
    expectNoOverflow(tester);
  });

  group('the monthly total', () {
    testWidgets('counts a yearly bill as a twelfth of itself', (tester) async {
      await _pump(
        tester,
        SubscriptionState(
          isLoading: false,
          subscriptions: [
            _sub('Netflix', amountMinor: 115000),
            _sub('Domain', amountMinor: 1200000, cycle: BillingCycle.yearly),
          ],
          actionSuccess: false,
        ),
      );

      // 1,150.00 a month and 12,000.00 a year is 2,150.00 a month.
      expect(find.textContaining('2,150.00'), findsOneWidget);
    });

    testWidgets('counts a weekly bill at 52 weeks a year', (tester) async {
      await _pump(
        tester,
        SubscriptionState(
          isLoading: false,
          subscriptions: [
            _sub('Gym', amountMinor: 100000, cycle: BillingCycle.weekly),
          ],
          actionSuccess: false,
        ),
      );

      // 1,000.00 a week is 4,333.33 a month, not the 4,000.00 that four
      // payments a month used to state.
      expect(find.textContaining('4,333.33'), findsOneWidget);
    });
  });

  group('how near a bill is', () {
    testWidgets('the day before reads as tomorrow, not "in 1 days"', (
      tester,
    ) async {
      await _pump(
        tester,
        SubscriptionState(
          isLoading: false,
          subscriptions: [_dueIn(1)],
          actionSuccess: false,
        ),
      );

      expect(find.text('Due tomorrow'), findsOneWidget);
      expect(find.textContaining('1 days'), findsNothing);
    });

    testWidgets('a late bill says how late it is', (tester) async {
      await _pump(
        tester,
        SubscriptionState(
          isLoading: false,
          subscriptions: [_dueIn(-4)],
          actionSuccess: false,
        ),
      );

      expect(find.text('Overdue by 4 days'), findsOneWidget);
    });

    testWidgets('a bill due today says so', (tester) async {
      await _pump(
        tester,
        SubscriptionState(
          isLoading: false,
          subscriptions: [_dueIn(0)],
          actionSuccess: false,
        ),
      );

      expect(find.text('Due today'), findsOneWidget);
    });
  });

  group('marking a bill paid', () {
    testWidgets('two taps log the payment once', (tester) async {
      final bloc = await _pump(
        tester,
        SubscriptionState(
          isLoading: false,
          subscriptions: [_dueIn(2)],
          actionSuccess: false,
        ),
      );

      await tester.tap(find.text('MARK PAID'));
      await tester.pump();

      // The label is a spinner now, and the button has stopped answering.
      final spinner = find.descendant(
        of: find.byType(SubscriptionDueRow),
        matching: find.byType(CircularProgressIndicator),
      );
      expect(spinner, findsOneWidget);

      await tester.tap(
        find.ancestor(of: spinner, matching: find.byType(InkWell)),
        warnIfMissed: false,
      );
      await tester.pump();

      verify(
        () => bloc.add(any(that: isA<MarkSubscriptionPaidRequested>())),
      ).called(1);
    });

    testWidgets('it says nothing until the write has landed', (tester) async {
      final states = StreamController<SubscriptionState>.broadcast();
      addTearDown(states.close);

      final loaded = SubscriptionState(
        isLoading: false,
        subscriptions: [_dueIn(2)],
        actionSuccess: false,
      );
      await _pump(tester, loaded, states: states.stream);

      await tester.tap(find.text('MARK PAID'));
      await tester.pump();

      // Still in flight: no claim about the payment yet.
      expect(find.textContaining('Payment logged'), findsNothing);

      states.add(loaded.copyWith(actionSuccess: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('Payment logged'), findsOneWidget);
    });

    testWidgets('a write that fails says so in the failure\u2019s own words', (
      tester,
    ) async {
      final states = StreamController<SubscriptionState>.broadcast();
      addTearDown(states.close);

      final loaded = SubscriptionState(
        isLoading: false,
        subscriptions: [_dueIn(2)],
        actionSuccess: false,
      );
      await _pump(tester, loaded, states: states.stream);

      await tester.tap(find.text('MARK PAID'));
      await tester.pump();

      states.add(loaded.copyWith(failure: const NetworkFailure()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('No internet connection'), findsOneWidget);
      expect(find.textContaining('Payment logged'), findsNothing);
    });

    testWidgets('the button is a button, and big enough to hit', (
      tester,
    ) async {
      await _pump(
        tester,
        SubscriptionState(
          isLoading: false,
          subscriptions: [_dueIn(2)],
          actionSuccess: false,
        ),
      );

      final button = find.ancestor(
        of: find.text('MARK PAID'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));

      final semantics = tester.getSemantics(find.text('MARK PAID'));
      expect(semantics.label, 'Mark Netflix paid');
      // The row's own description stays a node of its own.
      expect(find.bySemanticsLabel(RegExp(r'^Netflix, ')), findsOneWidget);
      expect(semantics.flagsCollection.isButton, isTrue);
    });
  });
}
