import 'dart:async';
import 'dart:ui' show Tristate;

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
import 'package:penny/presentation/pages/settings/currency_settings_page.dart';
import 'package:penny/presentation/pages/settings/widgets/currency_option_card.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

/// The currency screen (audit H30).
///
/// What matters here is not the list — it is that the setting which relabels
/// every amount in Fynx asks before it changes anything, waits for the write,
/// and says so when the write is refused. Before this it dispatched and
/// popped on the next line, so a failed save looked like a successful one.
void main() {
  setUpAll(() {
    registerFallbackValue(const AuthFinancialProfileUpdated());
  });

  UserEntity account({String currency = 'PKR'}) =>
      UserEntity(id: 'u1', email: 'someone@example.com', currency: currency);

  /// An [AuthBloc] whose state the test drives, so a save can be made to
  /// land or to fail.
  ({FakeAuthBloc bloc, StreamController<AuthState> states}) drivenAccount({
    String currency = 'PKR',
  }) {
    final states = StreamController<AuthState>.broadcast();
    addTearDown(states.close);
    final bloc = FakeAuthBloc();
    whenListen(
      bloc,
      states.stream,
      initialState: AuthState.authenticated(account(currency: currency)),
    );
    return (bloc: bloc, states: states);
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    required AuthBloc auth,
    Brightness brightness = Brightness.dark,
    double textScale = 1.0,
    Size size = const Size(390, 1200),
  }) async {
    // Pushed as a route, so a screen that closes itself has somewhere to go
    // back to — which is the whole point of half of these tests.
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CurrencySettingsPage(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      brightness: brightness,
      textScale: textScale,
      size: size,
      aboveNavigator: (app) =>
          BlocProvider<AuthBloc>.value(value: auth, child: app),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField), query);
    await tester.pumpAndSettle();
  }

  Finder cardFor(String code) =>
      find.byWidgetPredicate((w) => w is CurrencyOptionCard && w.code == code);

  group('the list', () {
    testWidgets('marks the currency the account is set to', (tester) async {
      await pumpPage(tester, auth: signedInAccount(currency: 'PKR'));
      await search(tester, 'pk');

      expect(
        tester.widget<CurrencyOptionCard>(cardFor('PKR')).selected,
        isTrue,
      );
      expectNoOverflow(tester);
    });

    testWidgets('announces each row as a radio in one group', (tester) async {
      await pumpPage(tester, auth: signedInAccount(currency: 'PKR'));
      await search(tester, 'pkr');

      final node = tester.getSemantics(cardFor('PKR'));
      expect(node.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(node.flagsCollection.isSelected, Tristate.isTrue);
      expect(node.label, contains('Pakistani Rupee'));
    });

    testWidgets('filters by code and by name', (tester) async {
      await pumpPage(tester, auth: signedInAccount());

      await search(tester, 'usd');
      expect(cardFor('USD'), findsOneWidget);
      expect(cardFor('PKR'), findsNothing);

      await search(tester, 'rupee');
      expect(cardFor('PKR'), findsOneWidget);
      expect(cardFor('INR'), findsOneWidget);
      expect(cardFor('USD'), findsNothing);
    });

    testWidgets('ignores stray spaces around the query', (tester) async {
      await pumpPage(tester, auth: signedInAccount());
      await search(tester, '  usd ');

      expect(cardFor('USD'), findsOneWidget);
    });

    testWidgets('offers a way back when nothing matches', (tester) async {
      await pumpPage(tester, auth: signedInAccount());
      await search(tester, 'zzz');

      expect(find.text('No currency matches that'), findsOneWidget);
      expect(find.byType(CurrencyOptionCard), findsNothing);

      // The clear button, not thirty taps of backspace.
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      expect(find.text('No currency matches that'), findsNothing);
      expect(find.byType(CurrencyOptionCard), findsWidgets);
      expectNoOverflow(tester);
    });
  });

  group('changing it', () {
    testWidgets('asks first, and says amounts are not converted', (
      tester,
    ) async {
      final auth = signedInAccount(currency: 'PKR');
      await pumpPage(tester, auth: auth);
      await search(tester, 'usd');
      await tester.tap(cardFor('USD'));
      await tester.pumpAndSettle();

      expect(find.text('Switch to US Dollar?'), findsOneWidget);
      expect(
        find.textContaining('does not convert past amounts'),
        findsOneWidget,
      );
      verifyNever(() => auth.add(any()));
    });

    testWidgets('a cancelled question changes nothing', (tester) async {
      final auth = signedInAccount(currency: 'PKR');
      await pumpPage(tester, auth: auth);
      await search(tester, 'usd');
      await tester.tap(cardFor('USD'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      verifyNever(() => auth.add(any()));
      expect(find.byType(CurrencySettingsPage), findsOneWidget);
    });

    testWidgets('a confirmed change saves and waits for the write', (
      tester,
    ) async {
      final driven = drivenAccount(currency: 'PKR');
      await pumpPage(tester, auth: driven.bloc);
      await search(tester, 'usd');
      await tester.tap(cardFor('USD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Switch'));
      await tester.pump();
      await tester.pump();

      final events = verify(() => driven.bloc.add(captureAny())).captured;
      expect(events, [const AuthFinancialProfileUpdated(currency: 'USD')]);

      // Still open, with the row saying so, until the write answers.
      expect(find.byType(CurrencySettingsPage), findsOneWidget);
      expect(tester.widget<CurrencyOptionCard>(cardFor('USD')).saving, isTrue);
    });

    testWidgets('closes once the new currency is really saved', (tester) async {
      final driven = drivenAccount(currency: 'PKR');
      await pumpPage(tester, auth: driven.bloc);
      await search(tester, 'usd');
      await tester.tap(cardFor('USD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Switch'));
      await tester.pump();

      driven.states.add(AuthState.authenticated(account(currency: 'USD')));
      await tester.pumpAndSettle();

      expect(find.byType(CurrencySettingsPage), findsNothing);
    });

    testWidgets('a refused save is reported and the screen stays', (
      tester,
    ) async {
      final driven = drivenAccount(currency: 'PKR');
      await pumpPage(tester, auth: driven.bloc);
      await search(tester, 'usd');
      await tester.tap(cardFor('USD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Switch'));
      await tester.pump();

      driven.states.add(const AuthState.error(NetworkFailure()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('No internet connection. Please try again.'),
        findsOneWidget,
      );
      expect(find.byType(CurrencySettingsPage), findsOneWidget);
      expect(tester.widget<CurrencyOptionCard>(cardFor('USD')).saving, isFalse);
    });

    testWidgets('a second row cannot be tapped while one is saving', (
      tester,
    ) async {
      final driven = drivenAccount(currency: 'PKR');
      await pumpPage(tester, auth: driven.bloc);
      await search(tester, 'd');
      await tester.tap(cardFor('USD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Switch'));
      await tester.pump();

      await tester.tap(cardFor('AED'), warnIfMissed: false);
      await tester.pump();

      final events = verify(() => driven.bloc.add(captureAny())).captured;
      expect(events, hasLength(1));
      expect(find.text('Switch to UAE Dirham?'), findsNothing);
    });

    testWidgets('tapping the one already in use just closes', (tester) async {
      final auth = signedInAccount(currency: 'PKR');
      await pumpPage(tester, auth: auth);
      await search(tester, 'pkr');
      await tester.tap(cardFor('PKR'));
      await tester.pumpAndSettle();

      expect(find.byType(CurrencySettingsPage), findsNothing);
      verifyNever(() => auth.add(any()));
    });
  });

  group('layout', () {
    testWidgets('holds at a 2x system font on a small phone', (tester) async {
      await pumpPage(
        tester,
        auth: signedInAccount(),
        textScale: 2.0,
        size: smallPhone,
      );
      await search(tester, 'dirham');

      expect(cardFor('AED'), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('renders in light mode', (tester) async {
      await pumpPage(
        tester,
        auth: signedInAccount(),
        brightness: Brightness.light,
      );

      expect(find.byType(CurrencyOptionCard), findsWidgets);
      expectNoOverflow(tester);
    });
  });
}
