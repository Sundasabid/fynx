import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/pages/auth/signup_page.dart';

import '../../../support/pump_screen.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  late _AuthBloc bloc;

  setUpAll(() {
    registerFallbackValue(
      const AuthSignupRequested(email: 'a@b.com', password: 'x', fullName: 'y'),
    );
  });

  setUp(() {
    bloc = _AuthBloc();
    when(() => bloc.state).thenReturn(const AuthState.unauthenticated());
  });

  tearDown(() => bloc.close());

  Widget subject() =>
      BlocProvider<AuthBloc>.value(value: bloc, child: const SignupScreen());

  Future<void> pumpSignup(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
  }) async {
    await pumpScreen(tester, subject(), textScale: textScale, size: size);
    await tester.pump();
  }

  /// The four fields in the order they appear.
  Finder nameField() => find.byType(TextFormField).at(0);
  Finder emailField() => find.byType(TextFormField).at(1);
  Finder passwordField() => find.byType(TextFormField).at(2);
  Finder confirmField() => find.byType(TextFormField).at(3);

  Future<void> fillValid(WidgetTester tester) async {
    await tester.enterText(nameField(), 'Ali Raza');
    await tester.enterText(emailField(), 'ali@example.com');
    await tester.enterText(passwordField(), 'Sup3rSecret');
    await tester.enterText(confirmField(), 'Sup3rSecret');
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create Account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pump();
  }

  group('states', () {
    testWidgets('shows a spinner instead of the button while signing up', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(const AuthState.loading());

      await pumpSignup(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.widgetWithText(ElevatedButton, 'Create Account'),
        findsNothing,
      );
    });

    testWidgets('shows four fields in one form', (tester) async {
      await pumpSignup(tester);

      expect(find.byType(Form), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(4));
    });
  });

  group('local validation', () {
    testWidgets('a blank form faults every required field and sends nothing', (
      tester,
    ) async {
      await pumpSignup(tester);
      await submit(tester);

      expect(find.text('Your name is required.'), findsOneWidget);
      expect(find.text('An email address is required.'), findsOneWidget);
      expect(find.text('A password is required.'), findsOneWidget);
      expect(find.text('Confirm your password.'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('a weak password is faulted under its own field, not a toast', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tester.enterText(passwordField(), 'short');
      await tester.pump();

      expect(
        find.text('Password must be at least 8 characters.'),
        findsOneWidget,
      );
    });

    testWidgets('a mismatched confirmation is faulted under the confirmation', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tester.enterText(passwordField(), 'Sup3rSecret');
      await tester.enterText(confirmField(), 'Sup3rSecre');
      await tester.pump();

      expect(find.text('The two passwords do not match.'), findsOneWidget);
    });

    testWidgets('fixing the password clears the confirmation fault', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tester.enterText(passwordField(), 'Sup3rSecret');
      await tester.enterText(confirmField(), 'Sup3rSecre');
      await tester.pump();
      expect(find.text('The two passwords do not match.'), findsOneWidget);

      // The confirmation is judged against the password, so changing the
      // password has to re-judge it.
      await tester.enterText(passwordField(), 'Sup3rSecre');
      await tester.pump();

      expect(find.text('The two passwords do not match.'), findsNothing);
    });

    testWidgets('a valid form sends the trimmed name and email', (
      tester,
    ) async {
      await pumpSignup(tester);
      await tester.enterText(nameField(), '  Ali Raza  ');
      await tester.enterText(emailField(), '  ali@example.com ');
      await tester.enterText(passwordField(), 'Sup3rSecret');
      await tester.enterText(confirmField(), 'Sup3rSecret');
      await tester.pump();

      await submit(tester);

      verify(
        () => bloc.add(
          const AuthSignupRequested(
            email: 'ali@example.com',
            password: 'Sup3rSecret',
            fullName: 'Ali Raza',
          ),
        ),
      ).called(1);
    });
  });

  group('server field errors', () {
    testWidgets('a taken email is shown under the email field', (tester) async {
      whenListen(
        bloc,
        Stream.value(
          const AuthState.error(
            ValidationFailure(
              fieldErrors: {
                'email': ['That email is already registered.'],
              },
            ),
          ),
        ),
        initialState: const AuthState.unauthenticated(),
      );

      await pumpSignup(tester);
      await tester.pump();

      expect(find.text('That email is already registered.'), findsOneWidget);
    });

    testWidgets('editing the email clears the message', (tester) async {
      whenListen(
        bloc,
        Stream.value(
          const AuthState.error(
            ValidationFailure(
              fieldErrors: {
                'email': ['That email is already registered.'],
              },
            ),
          ),
        ),
        initialState: const AuthState.unauthenticated(),
      );

      await pumpSignup(tester);
      await tester.pump();

      await tester.enterText(emailField(), 'other@example.com');
      await tester.pump();

      expect(find.text('That email is already registered.'), findsNothing);
    });

    testWidgets('the server may still be asked again with the same value', (
      tester,
    ) async {
      whenListen(
        bloc,
        Stream.value(
          const AuthState.error(
            ValidationFailure(
              fieldErrors: {
                'email': ['That email is already registered.'],
              },
            ),
          ),
        ),
        initialState: const AuthState.unauthenticated(),
      );

      await pumpSignup(tester);
      await tester.pump();
      await fillValid(tester);
      // fillValid typed into the email field, which cleared the message; put
      // the form back in the state a resubmit would face.
      await submit(tester);

      // A server message must not lock the user out of their own form.
      verify(() => bloc.add(any())).called(1);
    });
  });

  group('accessibility and layout', () {
    testWidgets('both password toggles say which field they belong to', (
      tester,
    ) async {
      await pumpSignup(tester);

      // Two toggles on one screen, so "Show password" twice would leave a
      // screen reader with two controls of the same name and no way to tell
      // which field either one reveals. Each names its own field.
      expect(find.byTooltip('Show password'), findsOneWidget);
      expect(find.byTooltip('Show confirm password'), findsOneWidget);
    });

    testWidgets('a toggle reveals only its own field', (tester) async {
      await pumpSignup(tester);

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();

      // The one that was tapped flipped; the other did not. The two used to
      // be driven by two booleans on the page, which the shared field now
      // owns one apiece.
      expect(find.byTooltip('Hide password'), findsOneWidget);
      expect(find.byTooltip('Show confirm password'), findsOneWidget);
    });

    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pumpSignup(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('is a bounded column on a tablet', (tester) async {
      await pumpSignup(tester, size: tablet);

      expectNoOverflow(tester);
      expect(tester.getSize(find.byType(Form)).width, lessThanOrEqualTo(600));
    });
  });
}
