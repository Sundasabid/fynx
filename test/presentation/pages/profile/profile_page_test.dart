// What the profile screen shows for an account, and what Log Out asks
// before it happens (audit H8).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/pages/profile/profile_page.dart';
import 'package:penny/presentation/pages/profile/widgets/profile_menu_tile.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

void main() {
  setUpAll(() => registerFallbackValue(AuthLogoutRequested()));

  Future<FakeAuthBloc> pump(
    WidgetTester tester, {
    UserEntity? user,
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    final auth = FakeAuthBloc();
    whenListen(
      auth,
      const Stream<AuthState>.empty(),
      initialState: AuthState.authenticated(
        user ??
            const UserEntity(
              id: 'u1',
              email: 'someone@example.com',
              fullName: 'Ali Raza',
              currency: 'PKR',
            ),
      ),
    );
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      BlocProvider<AuthBloc>.value(value: auth, child: const ProfilePage()),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    return auth;
  }

  testWidgets('it shows the name and how to reach the account', (tester) async {
    await pump(tester);

    expect(find.text('Ali Raza'), findsOneWidget);
    expect(find.text('someone@example.com'), findsOneWidget);
  });

  testWidgets('a phone number is preferred over the email', (tester) async {
    await pump(
      tester,
      user: const UserEntity(
        id: 'u1',
        email: 'someone@example.com',
        fullName: 'Ali Raza',
        phoneNumber: '+92 300 1234567',
        currency: 'PKR',
      ),
    );

    expect(find.text('+92 300 1234567'), findsOneWidget);
    expect(find.text('someone@example.com'), findsNothing);
  });

  testWidgets('an account with no name still has an avatar', (tester) async {
    await pump(
      tester,
      user: const UserEntity(
        id: 'u1',
        email: 'someone@example.com',
        currency: 'PKR',
      ),
    );

    expect(find.text('U'), findsOneWidget);
    expect(find.text('User'), findsOneWidget);
  });

  testWidgets('two initials, from the first two words of the name', (
    tester,
  ) async {
    await pump(
      tester,
      user: const UserEntity(
        id: 'u1',
        email: 'someone@example.com',
        fullName: 'ali raza khan',
        currency: 'PKR',
      ),
    );

    expect(find.text('AR'), findsOneWidget);
  });

  testWidgets('both ways further into the app are offered', (tester) async {
    await pump(tester);

    expect(find.byType(ProfileMenuTile), findsNWidgets(2));
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Privacy & Security'), findsOneWidget);
  });

  testWidgets('logging out asks first, and Cancel logs nobody out', (
    tester,
  ) async {
    final auth = await pump(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Log Out'));
    await tester.pumpAndSettle();

    expect(find.text('Are you sure you want to log out?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    verifyNever(() => auth.add(any(that: isA<AuthLogoutRequested>())));
    // The confirming half of this dialog also routes with go_router, so it
    // is exercised where the router is built, not here.
  });

  testWidgets('a small phone at a 2x font scrolls instead of overflowing', (
    tester,
  ) async {
    await pump(tester, textScale: 2.0, size: smallPhone);
    expectNoOverflow(tester);
  });

  testWidgets('it reads in light mode too', (tester) async {
    await pump(tester, brightness: Brightness.light);

    expect(find.text('Ali Raza'), findsOneWidget);
    expectNoOverflow(tester);
  });
}
