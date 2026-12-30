// Audit reference: AUDIT_REPORT.md — H24 (a sheet that moved money and closed
// before it knew whether the move had landed), M9 and H8.
//
// This sheet moves money, so the tests care most about what it says when the
// move does not happen.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/widgets/penny_primary_button.dart';
import 'package:penny/domain/entities/vault.dart';
import 'package:penny/presentation/bloc/vault/vault_bloc.dart';
import 'package:penny/presentation/bloc/vault/vault_event.dart';
import 'package:penny/presentation/bloc/vault/vault_state.dart';
import 'package:penny/presentation/pages/vault/fund_vault_modal.dart';

import '../../../support/pump_screen.dart';

class _VaultBloc extends MockBloc<VaultEvent, VaultState>
    implements VaultBloc {}

class _Observer extends Mock implements NavigatorObserver {}

VaultEntity _vault({int targetMinor = 100000, int savedMinor = 0}) =>
    VaultEntity(
      id: 'v1',
      name: 'Emergency Fund',
      targetAmountMinor: targetMinor,
      savedAmountMinor: savedMinor,
      colorHex: '#00E5FF',
      iconName: 'savings',
      createdAt: DateTime(2026, 12, 1),
    );

void main() {
  late _VaultBloc vaults;
  late StreamController<VaultState> states;

  final idle = VaultState.initial();

  setUpAll(() {
    registerFallbackValue(LoadVaultsRequested());
    registerFallbackValue(
      MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
    );
  });

  setUp(() {
    vaults = _VaultBloc();
    states = StreamController<VaultState>.broadcast();
    whenListen(vaults, states.stream, initialState: idle);
  });

  tearDown(() async {
    await states.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    VaultEntity? vault,
    double textScale = 1.0,
    Size size = const Size(390, 1200),
    Brightness brightness = Brightness.dark,
    NavigatorObserver? observer,
  }) async {
    await pumpScreen(
      tester,
      BlocProvider<VaultBloc>.value(
        value: vaults,
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FundVaultModal(vault: vault ?? _vault(), symbol: '₨'),
          ),
        ),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
      observer: observer,
      disableAnimations: true,
    );
    await tester.pump();
  }

  Future<void> stepUp(WidgetTester tester, {int times = 1}) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.byTooltip('Put in more'));
      await tester.pump();
    }
  }

  /// Taps the primary button by widget, not by label.
  ///
  /// Once a write is in flight the label becomes a spinner, so a finder on
  /// the text matches nothing and a second tap cannot even be attempted.
  Future<void> tapTransfer(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(PennyPrimaryButton));
    await tester.pump();
    await tester.tap(find.byType(PennyPrimaryButton), warnIfMissed: false);
    await tester.pump();
  }

  List<VaultEntity> written() => verify(() => vaults.add(captureAny())).captured
      .whereType<UpdateVaultRequested>()
      .map((event) => event.vault)
      .toList();

  group('choosing an amount', () {
    testWidgets('opens at nothing, with the transfer not offered', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text('0'), findsOneWidget);

      await tapTransfer(tester);
      verifyNever(() => vaults.add(any()));
    });

    testWidgets('the stepper moves in tens', (tester) async {
      await pump(tester);

      await stepUp(tester, times: 3);

      expect(find.text('30'), findsOneWidget);
    });

    testWidgets('the stepper stops at what the vault still needs', (
      tester,
    ) async {
      // 250 left to find, so the steps are 10, 20 … 250 and no further.
      await pump(
        tester,
        vault: _vault(targetMinor: 125000, savedMinor: 100000),
      );

      await stepUp(tester, times: 30);

      expect(find.text('250'), findsOneWidget);
    });

    testWidgets('a vault that needs nothing says so', (tester) async {
      await pump(
        tester,
        vault: _vault(targetMinor: 100000, savedMinor: 100000),
      );

      expect(find.text('VAULT FULLY FUNDED'), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    });

    testWidgets('the slider reads out money, not a raw number', (tester) async {
      await pump(tester);

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.semanticFormatterCallback?.call(1250), '₨1,250');
    });
  });

  group('depositing', () {
    testWidgets('adds the amount to what the vault already holds', (
      tester,
    ) async {
      await pump(tester, vault: _vault(savedMinor: 20000));

      await stepUp(tester, times: 2);
      await tapTransfer(tester);

      expect(written().single.savedAmountMinor, 22000);
    });

    testWidgets('the sheet waits, and does not close, until the write lands', (
      tester,
    ) async {
      final observer = _Observer();
      await pump(tester, observer: observer);

      await stepUp(tester);
      await tapTransfer(tester);

      verifyNever(() => observer.didPop(any(), any()));

      states.add(idle.copyWith(actionSuccess: true));
      await tester.pump();
      await tester.pump();

      verify(() => observer.didPop(any(), any())).called(1);
    });

    testWidgets('a deposit that failed is said, and the sheet stays open', (
      tester,
    ) async {
      final observer = _Observer();
      await pump(tester, observer: observer);

      await stepUp(tester);
      await tapTransfer(tester);

      states.add(idle.copyWith(failure: const NetworkFailure()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
      verifyNever(() => observer.didPop(any(), any()));
    });

    testWidgets('two quick taps move the money once', (tester) async {
      await pump(tester);

      await stepUp(tester);
      await tapTransfer(tester);
      await tapTransfer(tester);

      expect(written(), hasLength(1));
    });
  });

  group('emptying', () {
    testWidgets('is not offered on an empty vault', (tester) async {
      await pump(tester);

      expect(find.text('Empty Vault (Withdraw All)'), findsNothing);
    });

    testWidgets('says how much it will hand back', (tester) async {
      await pump(tester, vault: _vault(savedMinor: 45000));

      await tester.tap(find.text('Empty Vault (Withdraw All)'));
      await tester.pumpAndSettle();

      expect(find.textContaining('₨450'), findsOneWidget);
      expect(find.textContaining('safe-to-spend'), findsOneWidget);
    });

    testWidgets('cancelling writes nothing', (tester) async {
      await pump(tester, vault: _vault(savedMinor: 45000));

      await tester.tap(find.text('Empty Vault (Withdraw All)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      verifyNever(() => vaults.add(any()));
    });

    testWidgets('confirming zeroes the vault and waits for the write', (
      tester,
    ) async {
      final observer = _Observer();
      await pump(tester, vault: _vault(savedMinor: 45000), observer: observer);

      await tester.tap(find.text('Empty Vault (Withdraw All)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CONFIRM'));
      // Not pumpAndSettle: the write is in flight, so the button is a
      // spinner and nothing will ever settle.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(written().single.savedAmountMinor, 0);
      // The dialog popped; the sheet itself has not.
      verify(() => observer.didPop(any(), any())).called(1);
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(tester, textScale: 2.0, size: smallPhone);
      await tester.pump();

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      await pump(tester, brightness: Brightness.light, size: phone);
      await tester.pump();

      expectNoOverflow(tester);
    });
  });
}
