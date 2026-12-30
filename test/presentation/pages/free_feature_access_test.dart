import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/domain/entities/vault.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/bloc/vault/vault_bloc.dart';
import 'package:penny/presentation/bloc/vault/vault_event.dart';
import 'package:penny/presentation/bloc/vault/vault_state.dart';
import 'package:penny/presentation/pages/export/export_page.dart';
import 'package:penny/presentation/pages/history/transaction_history_page.dart';
import 'package:penny/presentation/pages/vault/create_vault_page.dart';

import '../../fakes/in_memory_transaction_repository.dart';
import 'package:penny/core/money/money.dart';

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

class _VaultBloc extends MockBloc<VaultEvent, VaultState>
    implements VaultBloc {}

VaultEntity _vault(String id) => VaultEntity(
  id: id,
  name: id,
  targetAmountMinor: Money.fromMajor(1000),
  savedAmountMinor: 0,
  colorHex: '#00E5FF',
  iconName: 'savings',
  createdAt: DateTime(2026),
);

void main() {
  setUpAll(() {
    registerFallbackValue(AddVaultRequested(_vault('fallback')));
  });

  testWidgets('history opens export without a subscription or auth bloc', (
    tester,
  ) async {
    final bloc = _TransactionBloc();
    whenListen(
      bloc,
      const Stream<TransactionState>.empty(),
      initialState: TransactionState.initial(),
    );
    addTearDown(bloc.close);

    // The screens navigate through the router now (audit M3), so the test
    // gives them the same two paths the real route table declares.
    final router = GoRouter(
      initialLocation: Routes.history,
      routes: [
        GoRoute(
          path: Routes.history,
          builder: (_, _) => const TransactionHistoryPage(),
        ),
        GoRoute(path: Routes.export, builder: (_, _) => const ExportPage()),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      RepositoryProvider<TransactionRepository>.value(
        // Both screens page straight from the repository now (audit C1).
        value: InMemoryTransactionRepository(),
        child: BlocProvider<TransactionBloc>.value(
          value: bloc,
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    expect(find.byType(ExportPage), findsOneWidget);
    expect(find.text('WHAT TO EXPORT'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a third vault can be saved without a subscription', (
    tester,
  ) async {
    final bloc = _VaultBloc();
    // Driven, not empty: the page waits for the write to land before it
    // closes, so this test has to be able to land it (audit H31).
    final states = StreamController<VaultState>.broadcast();
    addTearDown(states.close);
    whenListen(
      bloc,
      states.stream,
      initialState: VaultState.initial().copyWith(
        vaults: [_vault('first'), _vault('second')],
      ),
    );
    addTearDown(bloc.close);

    await tester.pumpWidget(
      BlocProvider<VaultBloc>.value(
        value: bloc,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateVaultPage()),
                ),
                child: const Text('New vault'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('New vault'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g., Japan Trip, New Car'),
      'Third goal',
    );
    await tester.enterText(find.widgetWithText(TextField, '0.00'), '2500');
    await tester.ensureVisible(find.text('CONSTRUCT VAULT'));
    await tester.tap(find.text('CONSTRUCT VAULT'));
    // Pumped rather than settled: the page waits for the write before it
    // closes, and the button turns into a spinner meanwhile, so there is no
    // settled state to wait for until the write lands (audit H31).
    await tester.pump();
    await tester.pump();

    states.add(VaultState.initial().copyWith(actionSuccess: true));
    await tester.pumpAndSettle();

    final event =
        verify(() => bloc.add(captureAny())).captured.single
            as AddVaultRequested;
    expect(event.vault.name, 'Third goal');
    expect(event.vault.targetAmountMinor, Money.fromMajor(2500));
    expect(find.text('New vault'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
