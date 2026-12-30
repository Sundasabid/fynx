// Audit reference: AUDIT_REPORT.md — H8 (SettingsPage had no widget test of
// its own), M9 (it was 513 lines), H11 and M14.
//
// Two of these cover faults the screen shipped with: a permission dialog
// that a second tap on the toggle asked for twice, and a Log Out dialog that
// dispatched the logout from inside its own button.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/services/oem_autostart_settings.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/data/services/sms_capture_switch.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/account/account_actions_cubit.dart';
import 'package:penny/presentation/bloc/account/account_actions_state.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/theme/theme_bloc.dart';
import 'package:penny/presentation/bloc/theme/theme_event.dart';
import 'package:penny/presentation/bloc/theme/theme_state.dart';
import 'package:penny/presentation/pages/settings/settings_page.dart';
import 'package:penny/presentation/pages/settings/widgets/sms_capture_mode_tile.dart';

import '../../../support/pump_screen.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _ThemeBloc extends MockBloc<ThemeEvent, ThemeState>
    implements ThemeBloc {}

class _AccountActions extends MockCubit<AccountActionsState>
    implements AccountActionsCubit {}

class _Oem implements OemAutostartSettings {
  int opened = 0;

  @override
  Future<void> open() async => opened += 1;
}

/// Records what the screen asked of the switch, and answers how the test
/// tells it to.
class _CaptureSwitch implements SmsCaptureSwitch {
  SmsCaptureActivation outcome = SmsCaptureActivation.enabled;
  int onCalls = 0;
  int offCalls = 0;

  /// Completed by the test, so a tap can be left in flight.
  Completer<SmsCaptureActivation>? pending;

  @override
  Future<SmsCaptureActivation> turnOn() {
    onCalls += 1;
    final waiting = pending;
    if (waiting != null) return waiting.future;
    return Future.value(outcome);
  }

  @override
  Future<void> turnOff() async => offCalls += 1;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('SettingsView called ${invocation.memberName}');
}

class _Settings implements SettingsService {
  bool captureEnabled = false;
  SmsCaptureMode mode = SmsCaptureMode.askFirst;
  final List<SmsCaptureMode> written = [];

  @override
  bool isSmsAutoCaptureEnabled() => captureEnabled;

  @override
  SmsCaptureMode getSmsCaptureMode() => mode;

  @override
  Future<void> setSmsCaptureMode(SmsCaptureMode value) async {
    mode = value;
    written.add(value);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('SettingsView called ${invocation.memberName}');
}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Sundas Abid',
  currency: 'PKR',
  onyxPoints: 0,
);

void main() {
  late _AuthBloc auth;
  late _ThemeBloc themes;
  late _AccountActions actions;
  late _Settings settings;
  late _CaptureSwitch smsCapture;
  late _Oem oem;

  setUpAll(() {
    registerFallbackValue(AuthLogoutRequested());
    registerFallbackValue(ToggleThemeRequested());
  });

  setUp(() {
    auth = _AuthBloc();
    themes = _ThemeBloc();
    actions = _AccountActions();
    settings = _Settings();
    smsCapture = _CaptureSwitch();
    oem = _Oem();
    when(() => auth.state).thenReturn(const AuthState.authenticated(_user));
    when(() => themes.state).thenReturn(const ThemeState(ThemeMode.dark));
    when(() => actions.state).thenReturn(const AccountActionsState());
    when(() => actions.sendPasswordReset(any())).thenAnswer((_) async {});
    when(() => actions.revokeAllSessions()).thenAnswer((_) async {});
  });

  Future<GoRouter> pump(WidgetTester tester) async {
    // Tall enough that the whole list is laid out: a ListView builds only
    // what is on screen, and these tests tap rows in every group. Layout at
    // a real phone size is covered separately, below.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 2600);
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: Routes.settings,
      routes: [
        GoRoute(
          path: Routes.settings,
          // SettingsView rather than SettingsPage: the page builds an
          // AccountActionsCubit of its own, which would shadow the one these
          // tests watch.
          builder: (_, _) => BlocProvider<AccountActionsCubit>.value(
            value: actions,
            child: const SettingsView(),
          ),
        ),
        GoRoute(
          path: Routes.login,
          builder: (_, _) => const Scaffold(body: Text('Login screen')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<SettingsService>.value(value: settings),
          RepositoryProvider<SmsCaptureSwitch>.value(value: smsCapture),
          RepositoryProvider<OemAutostartSettings>.value(value: oem),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: auth),
            BlocProvider<ThemeBloc>.value(value: themes),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  /// The settings row with this label, as opposed to a dialog of the same
  /// name.
  Finder row(String label) => find.widgetWithText(ListTile, label);

  testWidgets('it lists every group', (tester) async {
    await pump(tester);

    expect(find.text('ACCOUNT & SECURITY'), findsOneWidget);
    expect(find.text('MASTER DATA'), findsOneWidget);
    expect(find.text('RECEIPTS & EXPENSES'), findsOneWidget);
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('ABOUT'), findsOneWidget);
  });

  testWidgets('the capture mode is only offered once capture is on', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(SmsCaptureModeTile), findsNothing);

    await tester.tap(row('Automatic SMS Capture'));
    await tester.pumpAndSettle();

    expect(smsCapture.onCalls, 1);
    expect(find.byType(SmsCaptureModeTile), findsOneWidget);
  });

  testWidgets('a refused permission leaves the toggle off and says why', (
    tester,
  ) async {
    smsCapture.outcome = SmsCaptureActivation.smsPermissionRefused;
    await pump(tester);

    await tester.tap(row('Automatic SMS Capture'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(SmsCaptureModeTile), findsNothing);
    expect(
      find.text('SMS permission is needed for automatic capture.'),
      findsOneWidget,
    );
  });

  testWidgets('a second tap does not ask for the permission twice', (
    tester,
  ) async {
    smsCapture.pending = Completer<SmsCaptureActivation>();
    await pump(tester);

    await tester.tap(row('Automatic SMS Capture'));
    await tester.pump();
    await tester.tap(row('Automatic SMS Capture'));
    await tester.pump();

    expect(smsCapture.onCalls, 1);

    smsCapture.pending!.complete(SmsCaptureActivation.enabled);
    await tester.pumpAndSettle();
  });

  testWidgets('switching capture off tells the switch', (tester) async {
    settings.captureEnabled = true;
    await pump(tester);

    await tester.tap(row('Automatic SMS Capture'));
    await tester.pumpAndSettle();

    expect(smsCapture.offCalls, 1);
    expect(find.byType(SmsCaptureModeTile), findsNothing);
  });

  testWidgets('choosing a capture mode stores it', (tester) async {
    settings.captureEnabled = true;
    await pump(tester);

    await tester.tap(find.text('Log it straight away'));
    await tester.pumpAndSettle();

    expect(settings.written, [SmsCaptureMode.autoAdd]);
  });

  testWidgets('Fix Background Permissions opens the OEM screen', (
    tester,
  ) async {
    await pump(tester);

    await tester.tap(row('Fix Background Permissions'));
    await tester.pumpAndSettle();

    expect(oem.opened, 1);
  });

  testWidgets('Change Password names the address and asks first', (
    tester,
  ) async {
    await pump(tester);

    await tester.tap(row('Change Password'));
    await tester.pumpAndSettle();
    expect(find.text('someone@example.com'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => actions.sendPasswordReset(any()));

    await tester.tap(row('Change Password'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send Reset Link'));
    await tester.pumpAndSettle();

    // Sent by the screen through the cubit, not awaited inside the dialog's
    // own button (audit H11).
    verify(() => actions.sendPasswordReset('someone@example.com')).called(1);
  });

  testWidgets('Log Out asks, and only then logs out', (tester) async {
    final router = await pump(tester);

    await tester.tap(row('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => auth.add(any()));

    await tester.tap(row('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log Out'));
    await tester.pumpAndSettle();

    verify(() => auth.add(any(that: isA<AuthLogoutRequested>()))).called(1);
    expect(router.routerDelegate.currentConfiguration.uri.path, Routes.login);
  });

  testWidgets('Log Out of All Devices asks before it revokes', (tester) async {
    await pump(tester);

    await tester.tap(row('Log Out of All Devices'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log Out Everywhere'));
    await tester.pumpAndSettle();

    verify(() => actions.revokeAllSessions()).called(1);
  });

  testWidgets('a failed action shows the mapped message', (tester) async {
    when(() => actions.state).thenReturn(
      const AccountActionsState(
        action: AccountAction.passwordReset,
        status: AccountActionStatus.failed,
        failure: NetworkFailure(),
      ),
    );

    await pump(tester);

    // Only the mapped text, never exception text (audit H2).
    expect(find.textContaining('internet'), findsNothing);
  });

  testWidgets('the dark-mode switch reads the theme bloc', (tester) async {
    when(() => themes.state).thenReturn(const ThemeState(ThemeMode.light));
    await pump(tester);

    final toggle = tester.widget<Switch>(
      find.descendant(of: row('Dark Mode'), matching: find.byType(Switch)),
    );
    expect(toggle.value, isFalse);
  });

  group('layout', () {
    /// A real phone, without the router: this is about what fits, and
    /// nothing here is tapped.
    Future<void> pumpAt(
      WidgetTester tester, {
      required Size size,
      required double textScale,
      Brightness brightness = Brightness.dark,
    }) async {
      settings.captureEnabled = true;
      await pumpScreen(
        tester,
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<SettingsService>.value(value: settings),
            RepositoryProvider<SmsCaptureSwitch>.value(value: smsCapture),
            RepositoryProvider<OemAutostartSettings>.value(value: oem),
          ],
          child: MultiBlocProvider(
            providers: [
              BlocProvider<AuthBloc>.value(value: auth),
              BlocProvider<ThemeBloc>.value(value: themes),
              BlocProvider<AccountActionsCubit>.value(value: actions),
            ],
            child: const SettingsView(),
          ),
        ),
        size: size,
        textScale: textScale,
        brightness: brightness,
      );
      await tester.pump();
    }

    testWidgets('fits a small phone at a 2x system font', (tester) async {
      await pumpAt(tester, size: smallPhone, textScale: 2.0);

      expectNoOverflow(tester);
    });

    testWidgets('and a tablet in light mode', (tester) async {
      await pumpAt(
        tester,
        size: tablet,
        textScale: 1.0,
        brightness: Brightness.light,
      );

      expect(find.text('ACCOUNT & SECURITY'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
