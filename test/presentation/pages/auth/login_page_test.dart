import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/pages/auth/login_page.dart';

import '../../../support/pump_screen.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _Settings extends Mock implements SettingsService {}

void main() {
  late _AuthBloc bloc;
  late _Settings settings;

  setUpAll(() {
    registerFallbackValue(const AuthLoginRequested('a@b.com', 'x'));
  });

  setUp(() {
    bloc = _AuthBloc();
    settings = _Settings();
    when(() => settings.getLastEmail()).thenAnswer((_) async => null);
    when(() => bloc.state).thenReturn(const AuthState.unauthenticated());
  });

  tearDown(() => bloc.close());

  Widget subject() => MultiBlocProvider(
    providers: [
      BlocProvider<AuthBloc>.value(value: bloc),
      RepositoryProvider<SettingsService>.value(value: settings),
    ],
    child: const LoginScreen(),
  );

  Future<void> pumpLogin(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
  }) async {
    await pumpScreen(tester, subject(), textScale: textScale, size: size);
    await tester.pump();
  }

  group('states', () {
    testWidgets('shows a spinner and no submit button while signing in', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(const AuthState.loading());

      await pumpLogin(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Continue'), findsNothing);
    });

    testWidgets('shows the form when signed out', (tester) async {
      await pumpLogin(tester);

      expect(find.byType(Form), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Continue'), findsOneWidget);
    });
  });

  group('local validation', () {
    testWidgets('a blank form faults both fields and sends nothing', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pump();

      expect(find.text('An email address is required.'), findsOneWidget);
      expect(find.text('Your password is required.'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('a malformed email is faulted under the field', (tester) async {
      await pumpLogin(tester);

      await tester.enterText(find.byType(TextFormField).first, 'ali@');
      await tester.pump();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
    });

    testWidgets('a weak but real password is accepted, because signing in is '
        'not choosing one', (tester) async {
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        'ali@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'abc');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pump();

      verify(
        () => bloc.add(const AuthLoginRequested('ali@example.com', 'abc')),
      ).called(1);
    });

    testWidgets('a valid form sends the trimmed email', (tester) async {
      await pumpLogin(tester);

      await tester.enterText(
        find.byType(TextFormField).first,
        '  ali@example.com  ',
      );
      await tester.enterText(find.byType(TextFormField).last, 'Sup3rSecret');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
      await tester.pump();

      verify(
        () => bloc.add(
          const AuthLoginRequested('ali@example.com', 'Sup3rSecret'),
        ),
      ).called(1);
    });
  });

  group('server field errors', () {
    testWidgets('a faulted field shows the server message under that field', (
      tester,
    ) async {
      whenListen(
        bloc,
        Stream.value(
          const AuthState.error(
            ValidationFailure(
              message: 'Please check the highlighted fields.',
              fieldErrors: {
                'email': ['No account uses that address.'],
              },
            ),
          ),
        ),
        initialState: const AuthState.unauthenticated(),
      );

      await pumpLogin(tester);
      await tester.pump();

      expect(find.text('No account uses that address.'), findsOneWidget);
    });

    testWidgets('editing the field clears the message it was about', (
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

      await pumpLogin(tester);
      await tester.pump();
      expect(find.text('No account uses that address.'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'other@example.com',
      );
      await tester.pump();

      expect(find.text('No account uses that address.'), findsNothing);
    });

    testWidgets('a failure about no one field leaves the fields unmarked', (
      tester,
    ) async {
      whenListen(
        bloc,
        Stream.value(const AuthState.error(NetworkFailure())),
        initialState: const AuthState.unauthenticated(),
      );

      await pumpLogin(tester);
      await tester.pump();

      expect(find.text('An email address is required.'), findsNothing);
      expect(find.text('Enter a valid email address.'), findsNothing);
    });
  });

  group('accessibility and layout', () {
    testWidgets('the password toggle says what it does', (tester) async {
      await pumpLogin(tester);

      expect(find.byTooltip('Show password'), findsOneWidget);

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();

      expect(find.byTooltip('Hide password'), findsOneWidget);
    });

    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pumpLogin(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });

    testWidgets('is a bounded column on a tablet', (tester) async {
      await pumpLogin(tester, size: tablet);

      expectNoOverflow(tester);
      // Without the bound the form card would be 834 pixels across, with a
      // password field wider than any password (audit M13).
      expect(tester.getSize(find.byType(Form)).width, lessThanOrEqualTo(600));
    });
  });
}
