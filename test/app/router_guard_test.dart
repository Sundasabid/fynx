import 'package:flutter_test/flutter_test.dart';
import 'package:penny/app/router.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';

/// The route guard is the one place that decides who may see what (audit M3),
/// so every branch of it is covered here.
void main() {
  group('redirectFor', () {
    test('holds the splash while the cached session is still resolving', () {
      expect(
        redirectFor(
          location: Routes.splash,
          status: AuthStatus.unknown,
          hasSeenOnboarding: true,
        ),
        isNull,
      );
    });

    test('sends anywhere else back to the splash while unknown', () {
      expect(
        redirectFor(
          location: Routes.dashboard,
          status: AuthStatus.unknown,
          hasSeenOnboarding: true,
        ),
        Routes.splash,
      );
    });

    test('a signed-out first-time user lands on onboarding', () {
      expect(
        redirectFor(
          location: Routes.dashboard,
          status: AuthStatus.unauthenticated,
          hasSeenOnboarding: false,
        ),
        Routes.onboarding,
      );
    });

    test('a signed-out returning user lands on login', () {
      expect(
        redirectFor(
          location: Routes.dashboard,
          status: AuthStatus.unauthenticated,
          hasSeenOnboarding: true,
        ),
        Routes.login,
      );
    });

    test('every protected path is closed to a signed-out user', () {
      const protected = [
        Routes.dashboard,
        Routes.history,
        Routes.receipts,
        Routes.chat,
        Routes.settings,
        Routes.addExpense,
        Routes.export,
        Routes.editProfile,
        Routes.creditScore,
      ];
      for (final path in protected) {
        expect(
          redirectFor(
            location: path,
            status: AuthStatus.unauthenticated,
            hasSeenOnboarding: true,
          ),
          Routes.login,
          reason: '$path must not open while signed out',
        );
      }
    });

    test('the public paths stay open to a signed-out user', () {
      const public = [
        Routes.login,
        Routes.signup,
        Routes.forgotPassword,
        Routes.verifyEmail,
        Routes.onboarding,
      ];
      for (final path in public) {
        expect(
          redirectFor(
            location: path,
            status: AuthStatus.unauthenticated,
            hasSeenOnboarding: true,
          ),
          isNull,
          reason: '$path must stay reachable while signed out',
        );
      }
    });

    test(
      'a signed-in user is moved off the splash and the sign-in screens',
      () {
        for (final path in const [Routes.splash, Routes.login, Routes.signup]) {
          expect(
            redirectFor(
              location: path,
              status: AuthStatus.authenticated,
              hasSeenOnboarding: true,
            ),
            Routes.dashboard,
            reason: '$path has nothing left to say to a signed-in user',
          );
        }
      },
    );

    test('a signed-in user is left alone on a protected path', () {
      expect(
        redirectFor(
          location: Routes.receipts,
          status: AuthStatus.authenticated,
          hasSeenOnboarding: true,
        ),
        isNull,
      );
    });

    test('onboarding is not forced on a signed-in user who skipped it', () {
      expect(
        redirectFor(
          location: Routes.dashboard,
          status: AuthStatus.authenticated,
          hasSeenOnboarding: false,
        ),
        isNull,
      );
    });
  });
}
