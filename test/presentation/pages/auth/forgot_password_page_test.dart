import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/pages/auth/forgot_password_page.dart';

import '../../../support/pump_screen.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  late _AuthBloc bloc;

  setUpAll(() {
    registerFallbackValue(const AuthForgotPasswordRequested('a@b.com'));
  });

  setUp(() {
    bloc = _AuthBloc();
    when(() => bloc.state).thenReturn(const AuthState.unauthenticated());
  });

  tearDown(() => bloc.close());

  Widget subject() => BlocProvider<AuthBloc>.value(
    value: bloc,
    child: const ForgotPasswordScreen(),
  );

  Future<void> pumpPage(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
  }) async {
    await pumpScreen(tester, subject(), textScale: textScale, size: size);
    await tester.pump();
  }

  Finder sendButton() => find.widgetWithText(ElevatedButton, 'Send Reset Link');

  group('states', () {
    testWidgets('shows the form when nothing has been sent', (tester) async {
      await pumpPage(tester);

      expect(find.text('Forgot Password?'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('shows a spinner inside the button while sending', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(const AuthState.loading());

      await pumpPage(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows the address it was sent to once it succeeds', (
      tester,
    ) async {
      // Emitted on demand rather than up front: the field the address is
      // typed into is gone once the success state arrives, so the order of
      // these two steps is the whole point of the test.
      final states = StreamController<AuthState>();
      addTearDown(states.close);
      whenListen(
        bloc,
        states.stream,
        initialState: const AuthState.unauthenticated(),
      );

      await pumpPage(tester);
      await tester.enterText(find.byType(TextFormField), 'ali@example.com');
      await tester.pump();

      states.add(const AuthState.passwordResetSuccess('ali@example.com'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Check Your Email'), findsOneWidget);
      expect(find.textContaining('ali@example.com'), findsWidgets);
    });
  });

  group('validation', () {
    testWidgets('a blank address is faulted and nothing is sent', (
      tester,
    ) async {
      await pumpPage(tester);

      await tester.tap(sendButton());
      await tester.pump();

      expect(find.text('An email address is required.'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('a malformed address is faulted under the field', (
      tester,
    ) async {
      await pumpPage(tester);

      await tester.enterText(find.byType(TextFormField), 'ali@');
      await tester.pump();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
    });

    testWidgets('a valid address is sent, trimmed', (tester) async {
      await pumpPage(tester);

      await tester.enterText(find.byType(TextFormField), '  ali@example.com  ');
      await tester.tap(sendButton());
      await tester.pump();

      verify(
        () => bloc.add(const AuthForgotPasswordRequested('ali@example.com')),
      ).called(1);
    });

    testWidgets('a server message about the address lands under the field', (
      tester,
    ) async {
      whenListen(
        bloc,
        Stream.value(
          const AuthState.error(
            ValidationFailure(
              fieldErrors: {
                'email': ['No account uses that address.'],
              },
            ),
          ),
        ),
        initialState: const AuthState.unauthenticated(),
      );

      await pumpPage(tester);
      await tester.pump();

      expect(find.text('No account uses that address.'), findsOneWidget);
    });
  });

  group('layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pumpPage(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('is a bounded column on a tablet', (tester) async {
      await pumpPage(tester, size: tablet);

      expectNoOverflow(tester);
      expect(tester.getSize(find.byType(Form)).width, lessThanOrEqualTo(600));
    });
  });
}
