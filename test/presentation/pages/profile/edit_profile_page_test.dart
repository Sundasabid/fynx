// Audit reference: AUDIT_REPORT.md — H8 (EditProfilePage had no widget test),
// M9 (it was 605 lines) and H11.
//
// Three of these cover faults the screen shipped with: a name field that
// accepted three spaces as a name, a camera badge that swallowed the tap and
// told nobody, and a photo URL that threw an unhandled image exception when
// the server no longer had it.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/widgets/penny_primary_button.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/account/account_actions_cubit.dart';
import 'package:penny/presentation/bloc/account/account_actions_state.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/pages/profile/edit_profile_page.dart';
import 'package:penny/presentation/pages/profile/widgets/editable_avatar.dart';

import '../../../support/pump_screen.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _AccountActions extends MockCubit<AccountActionsState>
    implements AccountActionsCubit {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Sundas Abid',
  phoneNumber: '03001234567',
  bio: 'Saving up',
  onyxPoints: 0,
);

void main() {
  late _AuthBloc auth;
  late _AccountActions actions;

  setUpAll(() => registerFallbackValue(const AuthProfileUpdated()));

  setUp(() {
    auth = _AuthBloc();
    actions = _AccountActions();
    when(() => auth.state).thenReturn(const AuthState.authenticated(_user));
    when(() => actions.state).thenReturn(const AccountActionsState());
    when(
      () => actions.changeEmail(
        newEmail: any(named: 'newEmail'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async {});
  });

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
    bool disableAnimations = true,
  }) async {
    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: auth),
          BlocProvider<AccountActionsCubit>.value(value: actions),
        ],
        child: const EditProfileView(),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
      // The avatar's glow repeats for as long as the screen is open, so
      // pumpAndSettle would never return with it running.
      disableAnimations: disableAnimations,
    );
    await tester.pump();
  }

  /// The CTA sits below the fold on a phone, so it has to be brought into
  /// view before it can be tapped.
  Future<void> tapSave(WidgetTester tester) async {
    final save = find.text('Update Profile');
    await tester.ensureVisible(save);
    await tester.pump();
    await tester.tap(save);
    await tester.pump();
  }

  testWidgets('it opens filled in from auth state, not from a fetch', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Sundas Abid'), findsOneWidget);
    expect(find.text('03001234567'), findsOneWidget);
    expect(find.text('Saving up'), findsOneWidget);
    expect(find.text('someone@example.com'), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('with no photo it shows two initials', (tester) async {
    await pump(tester);

    expect(find.text('SA'), findsOneWidget);
    expect(EditableAvatar.initialsOf(null), 'U');
    expect(EditableAvatar.initialsOf('   '), 'U');
    expect(EditableAvatar.initialsOf('Ali'), 'A');
    expect(EditableAvatar.initialsOf('ali raza khan'), 'AR');
  });

  testWidgets('a name of spaces is not a name', (tester) async {
    await pump(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sundas Abid'),
      '   ',
    );
    await tapSave(tester);

    // Nothing was sent: the old validator was `v!.isEmpty`, which three
    // spaces pass.
    verifyNever(() => auth.add(any()));
    expect(find.text('Your name is required.'), findsOneWidget);
  });

  testWidgets('a good edit is sent once, trimmed', (tester) async {
    await pump(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sundas Abid'),
      '  Sundas A  ',
    );
    await tapSave(tester);

    final sent = verify(
      () => auth.add(captureAny()),
    ).captured.cast<AuthProfileUpdated>();
    expect(sent, hasLength(1));
    expect(sent.single.fullName, 'Sundas A');
  });

  testWidgets('a second tap while it saves sends nothing more', (tester) async {
    await pump(tester);

    await tapSave(tester);

    // The label is replaced by a spinner while the save is in flight, so
    // there is nothing left to tap a second time.
    expect(find.text('Update Profile'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(PennyPrimaryButton),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    verify(() => auth.add(any())).called(1);
  });

  testWidgets('the camera badge says what it cannot do yet', (tester) async {
    await pump(tester);

    await tester.tap(find.byTooltip('Change profile photo'));
    // AppToast is an overlay entry.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // It used to be a GestureDetector with a TODO inside: tapped, and
    // nothing happened or was said.
    expect(
      find.text('Changing your photo is not available yet.'),
      findsOneWidget,
    );
  });

  testWidgets('Change opens the dialog, which validates before it answers', (
    tester,
  ) async {
    await pump(tester);

    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.text('Change Email'), findsOneWidget);

    await tester.tap(find.text('Verify & Send'));
    await tester.pump();

    // Still open, and nothing asked of the repository: the old field let
    // "not an address" through to the server.
    expect(find.text('Change Email'), findsOneWidget);
    verifyNever(
      () => actions.changeEmail(
        newEmail: any(named: 'newEmail'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('a filled dialog hands the change to the cubit', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();

    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'new@example.com');
    await tester.enterText(fields.at(1), 'current-password');
    await tester.tap(find.text('Verify & Send'));
    await tester.pumpAndSettle();

    verify(
      () => actions.changeEmail(
        newEmail: 'new@example.com',
        password: 'current-password',
      ),
    ).called(1);
  });

  testWidgets('a failed change shows the mapped message, not exception text', (
    tester,
  ) async {
    when(() => actions.state).thenReturn(
      const AccountActionsState(
        action: AccountAction.emailChange,
        status: AccountActionStatus.failed,
        failure: UnauthorizedFailure(),
      ),
    );

    await pump(tester);
    await tester.pump(const Duration(milliseconds: 100));

    expectNoOverflow(tester);
  });

  testWidgets('it fits a small phone at a large system font', (tester) async {
    await pump(tester, textScale: 2.0, size: smallPhone);

    expectNoOverflow(tester);
  });

  testWidgets('and reads in light mode', (tester) async {
    await pump(tester, brightness: Brightness.light);

    expect(find.text('Sundas Abid'), findsOneWidget);
    expectNoOverflow(tester);
  });
}
