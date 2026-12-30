// Audit reference: AUDIT_REPORT.md — H31 (a form that minted a second vault on
// a second tap and closed before it knew the first had been saved), M9 and H8.
//
// The duplicate is the one worth guarding: each tap generated a fresh UUID, so
// two taps were two different vaults and neither the app nor the server could
// tell they were the same intention.
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/presentation/bloc/vault/vault_bloc.dart';
import 'package:penny/presentation/bloc/vault/vault_event.dart';
import 'package:penny/presentation/bloc/vault/vault_state.dart';
import 'package:penny/presentation/pages/vault/create_vault_page.dart';
import 'package:penny/presentation/pages/vault/widgets/construct_vault_button.dart';
import 'package:penny/presentation/pages/vault/widgets/vault_colour_picker.dart';

import '../../../support/pump_screen.dart';

class _VaultBloc extends MockBloc<VaultEvent, VaultState>
    implements VaultBloc {}

void main() {
  late _VaultBloc vaults;
  late StreamController<VaultState> states;

  final idle = VaultState.initial();

  setUpAll(() {
    registerFallbackValue(LoadVaultsRequested());
  });

  setUp(() {
    vaults = _VaultBloc();
    states = StreamController<VaultState>.broadcast();
    whenListen(vaults, states.stream, initialState: idle);
  });

  tearDown(() async {
    await states.close();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    Brightness brightness = Brightness.dark,
    double textScale = 1.0,
    Size size = const Size(390, 1000),
  }) async {
    // Pushed as a route, so "does it close itself?" is a real question.
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CreateVaultPage(),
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
          BlocProvider<VaultBloc>.value(value: vaults, child: app),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> fillIn(
    WidgetTester tester, {
    String name = 'Japan Trip',
    String amount = '2500',
  }) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g., Japan Trip, New Car'),
      name,
    );
    await tester.enterText(find.widgetWithText(TextField, '0.00'), amount);
    await tester.pump();
  }

  /// The six swatches scroll sideways, so the last of them is off the right
  /// edge of a phone until the row is scrolled.
  Future<void> pickColour(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.bySemanticsLabel(name));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(name));
    await tester.pumpAndSettle();
  }

  Future<void> construct(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(ConstructVaultButton));
    await tester.pump();
    await tester.tap(find.byType(ConstructVaultButton), warnIfMissed: false);
    await tester.pump();
    await tester.pump();
  }

  group('the form', () {
    testWidgets('says what is missing, under the field it is missing from', (
      tester,
    ) async {
      await pumpPage(tester);
      await construct(tester);

      expect(find.text('A vault name is required.'), findsOneWidget);
      expect(find.text('A goal is required.'), findsOneWidget);
      verifyNever(() => vaults.add(any()));
    });

    testWidgets('refuses a goal of zero', (tester) async {
      await pumpPage(tester);
      await fillIn(tester, amount: '0');
      await construct(tester);

      expect(find.text('A goal must be more than zero.'), findsOneWidget);
      verifyNever(() => vaults.add(any()));
    });

    testWidgets('refuses a one-letter name', (tester) async {
      await pumpPage(tester);
      await fillIn(tester, name: 'J');
      await construct(tester);

      expect(
        find.text('A vault name must be at least 2 characters.'),
        findsOneWidget,
      );
      verifyNever(() => vaults.add(any()));
    });

    testWidgets('saves the trimmed name, the amount in paise and the colour', (
      tester,
    ) async {
      await pumpPage(tester);
      await fillIn(tester, name: '  Japan Trip  ', amount: '2500.50');

      await pickColour(tester, 'Gold');
      await construct(tester);

      final event =
          verify(() => vaults.add(captureAny())).captured.single
              as AddVaultRequested;
      expect(event.vault.name, 'Japan Trip');
      expect(event.vault.targetAmountMinor, 250050);
      expect(event.vault.savedAmountMinor, 0);
      expect(event.vault.colorHex, '#FFD700');
    });
  });

  group('saving', () {
    testWidgets('a second tap cannot make a second vault', (tester) async {
      await pumpPage(tester);
      await fillIn(tester);
      await construct(tester);
      await construct(tester);

      expect(verify(() => vaults.add(captureAny())).captured, hasLength(1));
    });

    testWidgets('closes once the vault is really saved', (tester) async {
      await pumpPage(tester);
      await fillIn(tester);
      await construct(tester);

      states.add(idle.copyWith(actionSuccess: true));
      await tester.pumpAndSettle();

      expect(find.byType(CreateVaultPage), findsNothing);
    });

    testWidgets('a refused save is reported and the form stays, ready to try '
        'again', (tester) async {
      await pumpPage(tester);
      await fillIn(tester);
      await construct(tester);

      states.add(idle.copyWith(failure: const NetworkFailure()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('No internet connection. Please try again.'),
        findsOneWidget,
      );
      expect(find.byType(CreateVaultPage), findsOneWidget);
      expect(
        tester
            .widget<ConstructVaultButton>(find.byType(ConstructVaultButton))
            .saving,
        isFalse,
      );
      expect(find.text('CONSTRUCT VAULT'), findsOneWidget);
    });
  });

  group('the colour', () {
    testWidgets('each swatch is a named choice in one group', (tester) async {
      await pumpPage(tester);

      final cyan = tester.getSemantics(find.bySemanticsLabel('Cyan'));
      expect(cyan.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(cyan.flagsCollection.isSelected, Tristate.isTrue);

      final gold = tester.getSemantics(find.bySemanticsLabel('Gold'));
      expect(gold.flagsCollection.isSelected, Tristate.isFalse);
    });

    testWidgets('picking one moves the selection', (tester) async {
      await pumpPage(tester);

      await pickColour(tester, 'Purple');

      expect(
        tester
            .widget<VaultColourPicker>(find.byType(VaultColourPicker))
            .selectedHex,
        '#8A2BE2',
      );
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Cyan'))
            .flagsCollection
            .isSelected,
        Tristate.isFalse,
      );
    });
  });

  group('layout', () {
    testWidgets('holds at a 2x system font on a small phone', (tester) async {
      await pumpPage(tester, textScale: 2.0, size: smallPhone);
      await fillIn(tester, amount: '1250000');

      expect(find.byType(ConstructVaultButton), findsOneWidget);
      expectNoOverflow(tester);
    });

    testWidgets('renders in light mode', (tester) async {
      await pumpPage(tester, brightness: Brightness.light);

      expect(find.text('CONSTRUCT VAULT'), findsOneWidget);
      expectNoOverflow(tester);
    });
  });
}
