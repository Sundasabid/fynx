// The vaults screen in each of its four states (audit H8).
//
// Its failure state used to print the message in red with no Retry, which
// left the user stuck on a screen that could not reload itself.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/domain/entities/vault.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/presentation/bloc/vault/vault_bloc.dart';
import 'package:penny/presentation/bloc/vault/vault_event.dart';
import 'package:penny/presentation/bloc/vault/vault_state.dart';
import 'package:penny/presentation/pages/vault/vaults_overview_page.dart';

import '../../../support/pump_screen.dart';

class _VaultBloc extends MockBloc<VaultEvent, VaultState>
    implements VaultBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

const _user = UserEntity(
  id: 'u1',
  email: 'someone@example.com',
  fullName: 'Someone',
  currency: 'PKR',
);

VaultEntity _vault(String name, {int saved = 500000}) => VaultEntity(
  id: name,
  name: name,
  targetAmountMinor: 1000000,
  savedAmountMinor: saved,
  colorHex: '#00E5FF',
  iconName: 'savings',
  createdAt: DateTime(2026, 6, 1),
);

Future<_VaultBloc> _pump(
  WidgetTester tester,
  VaultState state, {
  double textScale = 1.0,
  Size size = phone,
}) async {
  final vaults = _VaultBloc();
  whenListen(vaults, const Stream<VaultState>.empty(), initialState: state);
  addTearDown(vaults.close);

  final auth = _AuthBloc();
  whenListen(
    auth,
    const Stream<AuthState>.empty(),
    initialState: const AuthState.authenticated(_user),
  );
  addTearDown(auth.close);

  await pumpScreen(
    tester,
    MultiBlocProvider(
      providers: [
        BlocProvider<VaultBloc>.value(value: vaults),
        BlocProvider<AuthBloc>.value(value: auth),
      ],
      child: const VaultsOverviewPage(),
    ),
    textScale: textScale,
    size: size,
  );
  return vaults;
}

void main() {
  setUpAll(() => registerFallbackValue(LoadVaultsRequested()));

  testWidgets('a first load shows a labelled spinner', (tester) async {
    await _pump(
      tester,
      const VaultState(isLoading: true, vaults: [], totalSavedInVaultsMinor: 0),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(CircularProgressIndicator)).label,
      contains('Loading vaults'),
    );
  });

  testWidgets('vaults appear once the data is in', (tester) async {
    await _pump(
      tester,
      VaultState(
        isLoading: false,
        vaults: [_vault('Hajj'), _vault('Laptop')],
        totalSavedInVaultsMinor: 1000000,
      ),
    );

    expect(find.text('Hajj'), findsOneWidget);
    expect(find.text('Laptop'), findsOneWidget);
    expect(find.text('YOUR VAULT IS EMPTY'), findsNothing);
  });

  testWidgets('an account with no vaults gets the empty state', (tester) async {
    await _pump(tester, VaultState.initial());

    expect(find.text('YOUR VAULT IS EMPTY'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a failed load offers Retry, and Retry reloads', (tester) async {
    final bloc = await _pump(
      tester,
      const VaultState(
        isLoading: false,
        vaults: [],
        failure: TimeoutFailure(),
        totalSavedInVaultsMinor: 0,
      ),
    );

    expect(find.text('That took too long. Please try again.'), findsOneWidget);
    expect(find.text('YOUR VAULT IS EMPTY'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    verify(() => bloc.add(any(that: isA<LoadVaultsRequested>()))).called(1);
  });

  testWidgets('a failed refresh keeps the vaults already on screen', (
    tester,
  ) async {
    await _pump(
      tester,
      VaultState(
        isLoading: false,
        vaults: [_vault('Hajj')],
        failure: const NetworkFailure(),
        totalSavedInVaultsMinor: 500000,
      ),
    );

    expect(find.text('Hajj'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('the empty state fits a small phone at a 2x font', (
    tester,
  ) async {
    await _pump(tester, VaultState.initial(), textScale: 2.0, size: smallPhone);

    expect(find.text('YOUR VAULT IS EMPTY'), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('a tablet is bounded rather than stretched', (tester) async {
    await _pump(tester, VaultState.initial(), size: tablet);

    expect(find.text('YOUR VAULT IS EMPTY'), findsOneWidget);
    expectNoOverflow(tester);
  });
}
