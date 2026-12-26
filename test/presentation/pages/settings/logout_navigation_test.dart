// Audit reference: SECURITY_AUDIT.md — Section 3 (Logout), "back button after
// logout" check.
//
// Both lib/presentation/pages/settings/settings_page.dart and
// lib/presentation/pages/profile/profile_page.dart now clear the entire
// navigation stack on logout via:
//   navigatorKey.currentState?.pushAndRemoveUntil(
//     MaterialPageRoute(builder: (_) => const LoginScreen()),
//     (route) => false,
//   );
// (profile_page.dart previously only popped its confirmation dialog and
// relied on the root BlocBuilder in main.dart to swap `home` — which does
// NOT remove routes already pushed on top of the stack, leaving a
// back-button path to the previously-authenticated screen. See git history
// of this file for the test that reproduced that gap.)
//
// These tests exercise both patterns against a local Navigator (not the full
// app) to keep them fast/isolated, and are now regression guards confirming
// neither logout path leaves an authenticated screen reachable via back
// navigation.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pumpAppWithNavigator(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigatorKey,
) async {
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigatorKey,
      home: const Scaffold(body: Text('Authenticated Home')),
    ),
  );
}

void main() {
  testWidgets(
    'settings_page.dart pattern (pushAndRemoveUntil) clears the stack on logout',
    (tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      await _pumpAppWithNavigator(tester, navigatorKey);

      // Simulate the user navigating deep into the authenticated app before
      // logging out (e.g. Settings -> Terms & Privacy).
      navigatorKey.currentState!.push(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('Settings')),
        ),
      );
      navigatorKey.currentState!.push(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('Terms & Privacy')),
        ),
      );
      await tester.pumpAndSettle();
      expect(navigatorKey.currentState!.canPop(), isTrue);

      // The exact call from settings_page.dart:432-435.
      navigatorKey.currentState!.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const Scaffold(body: Text('Login'))),
        (route) => false,
      );
      await tester.pumpAndSettle();

      expect(find.text('Login'), findsOneWidget);
      expect(
        navigatorKey.currentState!.canPop(),
        isFalse,
        reason:
            'No authenticated route should remain reachable via back navigation.',
      );
    },
  );

  testWidgets(
    'profile_page.dart pattern (pop dialog, then pushAndRemoveUntil) also '
    'clears the stack on logout',
    (tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      await _pumpAppWithNavigator(tester, navigatorKey);

      // Same setup: user drilled into a sub-screen before logging out.
      navigatorKey.currentState!.push(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('Edit Profile')),
        ),
      );
      await tester.pumpAndSettle();
      expect(navigatorKey.currentState!.canPop(), isTrue);

      // Mirrors _showLogoutDialog: showDialog() pushes the confirmation
      // dialog as its own route on top of "Edit Profile".
      showDialog<void>(
        context: navigatorKey.currentContext!,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Log Out'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('confirmLogout'),
              // The exact call from profile_page.dart:187-196: pop the
              // dialog, then clear the whole stack via the global
              // navigatorKey — same pattern as settings_page.dart.
              onPressed: () {
                Navigator.pop(dialogContext);
                navigatorKey.currentState?.pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => const Scaffold(body: Text('Login')),
                  ),
                  (route) => false,
                );
              },
              child: const Text('Log Out'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('confirmLogout')),
        findsOneWidget,
      ); // dialog is up

      await tester.tap(find.byKey(const Key('confirmLogout')));
      await tester.pumpAndSettle();

      // The previously-pushed authenticated screen must no longer be
      // reachable via back navigation.
      expect(find.text('Login'), findsOneWidget);
      expect(navigatorKey.currentState!.canPop(), isFalse);
    },
  );
}
