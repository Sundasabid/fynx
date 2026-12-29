// Audit reference: AUDIT_REPORT.md — H8 (screens without widget tests), M9
// (a screen hidden at the foot of another screen's file).
//
// VerifyEmailScreen used to live at the bottom of signup_page.dart and had no
// tests of its own. Two of these cover faults it shipped with: a success toast
// raised before the resend request was made, and an "I've Verified" tap that
// produced no visible result at all when the address was still unverified.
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
import 'package:penny/presentation/pages/auth/verify_email_page.dart';

import '../../../support/pump_screen.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

const _email = 'ali@example.com';
const _password = 'Str0ng!pass';

void main() {
  late _AuthBloc bloc;

  /// The session's emissions, driven by each test. The screen has to be told
  /// what came back *after* it asked, which a fixed stream cannot do.
  late StreamController<AuthState> session;

  setUpAll(() {
    registerFallbackValue(const AuthLoginRequested(_email, _password));
  });

  setUp(() {
    bloc = _AuthBloc();
    session = StreamController<AuthState>.broadcast();
    // whenListen keeps bloc.state in step with the last value added.
    whenListen(
      bloc,
      session.stream,
      initialState: const AuthState.signupSuccess(_email),
    );
  });

  tearDown(() async {
    await session.close();
    await bloc.close();
  });

  /// One emission, and the frames the toast it may raise needs.
  Future<void> emit(WidgetTester tester, AuthState state) async {
    session.add(state);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> pumpVerify(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
  }) async {
    await pumpScreen(
      tester,
      BlocProvider<AuthBloc>.value(
        value: bloc,
        child: const VerifyEmailScreen(email: _email, password: _password),
      ),
      textScale: textScale,
      size: size,
    );
    await tester.pump();
  }

  Finder recheck() => find.widgetWithText(ElevatedButton, "I've Verified");
  Finder resend() => find.widgetWithText(OutlinedButton, 'Resend Email');

  group('what it shows', () {
    testWidgets('names the address the link went to', (tester) async {
      await pumpVerify(tester);

      expect(find.textContaining(_email), findsOneWidget);
      expect(recheck(), findsOneWidget);
      expect(resend(), findsOneWidget);
    });

    testWidgets('the password never appears on screen', (tester) async {
      await pumpVerify(tester);

      expect(find.textContaining(_password), findsNothing);
    });
  });

  group('asking again', () {
    testWidgets("I've Verified runs a sign-in with the held credentials", (
      tester,
    ) async {
      await pumpVerify(tester);

      await tester.tap(recheck());
      await tester.pump();

      verify(
        () => bloc.add(const AuthLoginRequested(_email, _password)),
      ).called(1);
    });

    testWidgets('Resend asks for another verification email', (tester) async {
      await pumpVerify(tester);

      await tester.tap(resend());
      await tester.pump();

      verify(
        () =>
            bloc.add(const AuthResendVerificationRequested(_email, _password)),
      ).called(1);
    });

    testWidgets('neither action can be started twice while one is running', (
      tester,
    ) async {
      await pumpVerify(tester);
      await emit(tester, const AuthState.loading());

      // A few impatient taps used to send a few emails.
      expect(tester.widget<ElevatedButton>(recheck()).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(resend()).onPressed, isNull);
    });
  });

  group('what it says about the answer', () {
    testWidgets('a resend reports success only once the request has landed', (
      tester,
    ) async {
      await pumpVerify(tester);

      await tester.tap(resend());
      await tester.pump();

      // The old screen toasted "Verification email resent!" here, before the
      // request had even been made.
      expect(find.textContaining('Verification email sent'), findsNothing);
    });

    testWidgets('a resend that lands says so', (tester) async {
      await pumpVerify(tester);
      await tester.tap(resend());
      await tester.pump();

      await emit(tester, const AuthState.loading());
      await emit(tester, const AuthState.unverified(_email));

      expect(find.textContaining('Verification email sent'), findsOneWidget);
    });

    testWidgets('a resend that fails says that, not that it worked', (
      tester,
    ) async {
      await pumpVerify(tester);
      await tester.tap(resend());
      await tester.pump();

      await emit(tester, const AuthState.loading());
      await emit(tester, const AuthState.error(NetworkFailure()));

      expect(find.textContaining('Verification email sent'), findsNothing);
      expect(
        find.textContaining(const NetworkFailure().userMessage),
        findsOneWidget,
      );
    });

    testWidgets('a still-unverified address after a recheck says so', (
      tester,
    ) async {
      await pumpVerify(tester);
      await tester.tap(recheck());
      await tester.pump();

      // The same state the screen already showed. Tapping used to look like a
      // dead button because nothing on screen changed.
      await emit(tester, const AuthState.loading());
      await emit(tester, const AuthState.unverified(_email));

      expect(find.textContaining('still unverified'), findsOneWidget);
    });

    testWidgets('a verified address says nothing: the router takes over', (
      tester,
    ) async {
      await pumpVerify(tester);
      await tester.tap(recheck());
      await tester.pump();

      await emit(tester, const AuthState.loading());
      await emit(tester, const AuthState.authenticated(UserEntity.empty));

      expect(find.textContaining('still unverified'), findsNothing);
    });
  });

  group('accessibility and layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pumpVerify(tester, textScale: 2.0, size: smallPhone);

      expectNoOverflow(tester);
    });
  });
}
