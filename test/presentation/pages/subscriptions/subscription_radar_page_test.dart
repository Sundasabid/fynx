// The subscriptions screen in each of its four states (audit H8).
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

SubscriptionEntity _sub(String name, {int amountMinor = 115000}) =>
    SubscriptionEntity(
      id: name,
      name: name,
      amountMinor: amountMinor,
      nextDueDate: DateTime(2027, 1, 15),
      cycle: BillingCycle.monthly,
      category: 'Entertainment',
    );

Future<_SubscriptionBloc> _pump(
  WidgetTester tester,
  SubscriptionState state, {
  double textScale = 1.0,
  Size size = phone,
}) async {
  final subs = _SubscriptionBloc();
  whenListen(
    subs,
    const Stream<SubscriptionState>.empty(),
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
}
