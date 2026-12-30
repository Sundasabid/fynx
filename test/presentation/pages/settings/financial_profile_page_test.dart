// What the financial profile screen does with what it is given, and what
// it claims about a save (audit H38, H8).
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/pages/settings/financial_profile_page.dart';

import '../../../support/pump_screen.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

UserEntity _user({int? monthlyIncomeMinor, String currency = 'PKR'}) =>
    UserEntity(
      id: 'u1',
      email: 'someone@example.com',
      fullName: 'Someone',
      currency: currency,
      monthlyIncomeMinor: monthlyIncomeMinor,
    );

void main() {
  setUpAll(
    () => registerFallbackValue(
      const AuthFinancialProfileUpdated(currency: 'PKR'),
    ),
  );

  Future<_AuthBloc> pump(
    WidgetTester tester, {
    UserEntity? user,
    Stream<AuthState>? states,
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    final auth = _AuthBloc();
    whenListen(
      auth,
      states ?? const Stream<AuthState>.empty(),
      initialState: AuthState.authenticated(
        user ?? _user(monthlyIncomeMinor: 5000000),
      ),
    );
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      BlocProvider<AuthBloc>.value(
        value: auth,
        child: const FinancialProfilePage(),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    return auth;
  }

  testWidgets('it opens on what the account already has', (tester) async {
    await pump(tester, user: _user(monthlyIncomeMinor: 5000000));

    // 50,000.00 saved as paise reads back as a figure, not as paise.
    expect(find.text('50000.00'), findsOneWidget);
    expect(find.textContaining('PKR'), findsWidgets);
  });

  testWidgets('an account with no income set opens on an empty field', (
    tester,
  ) async {
    await pump(tester, user: _user());

    expect(find.text('e.g. 50000'), findsOneWidget);
  });

  testWidgets('an unreadable figure is refused, not saved as nothing', (
    tester,
  ) async {
    final auth = await pump(tester, user: _user(monthlyIncomeMinor: 5000000));

    await tester.enterText(find.byType(TextField), 'fifty thousand');
    await tester.tap(find.text('Save Changes'));
    await tester.pump();

    expect(find.textContaining('Enter an amount like 50000'), findsOneWidget);
    verifyNever(() => auth.add(any(that: isA<AuthFinancialProfileUpdated>())));
  });

  testWidgets('two taps save once', (tester) async {
    final states = StreamController<AuthState>.broadcast();
    addTearDown(states.close);

    final auth = await pump(
      tester,
      user: _user(monthlyIncomeMinor: 5000000),
      states: states.stream,
    );

    await tester.enterText(find.byType(TextField), '60000');
    await tester.tap(find.text('Save Changes'));
    await tester.pump();

    // The label is a spinner now, so the second tap lands on a dead button.
    expect(find.text('Save Changes'), findsNothing);
    await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
    await tester.pump();

    verify(
      () => auth.add(any(that: isA<AuthFinancialProfileUpdated>())),
    ).called(1);
  });

  testWidgets('it claims nothing until the write has landed', (tester) async {
    final states = StreamController<AuthState>.broadcast();
    addTearDown(states.close);

    await pump(
      tester,
      user: _user(monthlyIncomeMinor: 5000000),
      states: states.stream,
    );

    await tester.enterText(find.byType(TextField), '60000');
    await tester.tap(find.text('Save Changes'));
    await tester.pump();

    expect(find.textContaining('updated'), findsNothing);

    states.add(AuthState.authenticated(_user(monthlyIncomeMinor: 6000000)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Financial profile updated'), findsOneWidget);
  });

  testWidgets('a failed write says so in the failure\u2019s own words', (
    tester,
  ) async {
    final states = StreamController<AuthState>.broadcast();
    addTearDown(states.close);

    await pump(
      tester,
      user: _user(monthlyIncomeMinor: 5000000),
      states: states.stream,
    );

    await tester.enterText(find.byType(TextField), '60000');
    await tester.tap(find.text('Save Changes'));
    await tester.pump();

    states.add(const AuthState.error(NetworkFailure()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.textContaining('updated'), findsNothing);
    // And the button is back, so the person can try again.
    expect(find.text('Save Changes'), findsOneWidget);
  });

  testWidgets('a small phone at a 2x font scrolls instead of overflowing', (
    tester,
  ) async {
    await pump(tester, textScale: 2.0, size: smallPhone);
    expectNoOverflow(tester);
  });

  testWidgets('it reads in light mode too', (tester) async {
    await pump(tester, brightness: Brightness.light);
    expectNoOverflow(tester);
  });
}
