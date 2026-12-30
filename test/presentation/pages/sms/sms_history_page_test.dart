// The forwarded-SMS history in each of its states (audit H8). The screen
// builds its own paginated cubit from the repository in scope, so the
// repository is what the test swaps.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/domain/entities/forwarded_sms.dart';
import 'package:penny/domain/repositories/forwarded_sms_repository.dart';
import 'package:penny/presentation/bloc/forwarded_sms/forwarded_sms_bloc.dart';
import 'package:penny/presentation/bloc/forwarded_sms/forwarded_sms_event.dart';
import 'package:penny/presentation/bloc/forwarded_sms/forwarded_sms_state.dart';
import 'package:penny/presentation/bloc/transaction_bloc.dart';
import 'package:penny/presentation/bloc/transaction_event.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/transaction_state.dart';
import 'package:penny/presentation/pages/sms/sms_history_page.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _ForwardedSmsBloc extends MockBloc<ForwardedSmsEvent, ForwardedSmsState>
    implements ForwardedSmsBloc {}

class _TransactionBloc extends MockBloc<TransactionEvent, TransactionState>
    implements TransactionBloc {}

/// Answers one page of forwarded messages, or fails.
class _FakeRepository implements ForwardedSmsRepository {
  _FakeRepository({this.failure, this.records = const [], this.hold});

  final Failure? failure;
  final List<ForwardedSmsEntity> records;
  final Completer<void>? hold;
  int pagesAsked = 0;

  @override
  Future<Result<PageResult<ForwardedSmsEntity>>> getForwardedSmsPage(
    PageRequest request,
  ) async {
    pagesAsked++;
    await hold?.future;
    final error = failure;
    if (error != null) return Err(error);
    return Ok(PageResult<ForwardedSmsEntity>.last(records));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not used here');
}

ForwardedSmsEntity _record(String id, {String? merchant, int? amountMinor}) =>
    ForwardedSmsEntity(
      id: id,
      rawText: 'Rs $amountMinor debited at ${merchant ?? 'somewhere'}',
      status: ForwardedSmsStatus.pendingApproval,
      merchantName: merchant,
      amountMinor: amountMinor,
      dateTime: DateTime(2027, 1, 15, 12),
    );

void main() {
  Future<_FakeRepository> pump(
    WidgetTester tester, {
    Failure? failure,
    List<ForwardedSmsEntity> records = const [],
    Completer<void>? hold,
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    final repository = _FakeRepository(
      failure: failure,
      records: records,
      hold: hold,
    );

    final sms = _ForwardedSmsBloc();
    whenListen(
      sms,
      const Stream<ForwardedSmsState>.empty(),
      initialState: ForwardedSmsInitial(),
    );
    addTearDown(sms.close);

    final transactions = _TransactionBloc();
    whenListen(
      transactions,
      const Stream<TransactionState>.empty(),
      initialState: TransactionState.initial(),
    );
    addTearDown(transactions.close);

    // The amounts are written in the account's own currency.
    final auth = signedInAccount();
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      RepositoryProvider<ForwardedSmsRepository>.value(
        value: repository,
        child: MultiBlocProvider(
          providers: [
            BlocProvider<ForwardedSmsBloc>.value(value: sms),
            BlocProvider<TransactionBloc>.value(value: transactions),
            BlocProvider<AuthBloc>.value(value: auth),
          ],
          child: const SmsHistoryPage(),
        ),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    await tester.pump();
    return repository;
  }

  testWidgets('a first load shows a spinner', (tester) async {
    final hold = Completer<void>();
    await pump(tester, hold: hold);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('an account with no messages is told what to do', (tester) async {
    await pump(tester);

    expect(find.textContaining('No SMS forwarded yet'), findsOneWidget);
    expect(find.byTooltip('Paste a bank SMS'), findsOneWidget);
  });

  testWidgets('the messages appear once the page is in', (tester) async {
    await pump(
      tester,
      records: [
        _record('a', merchant: 'Daraz', amountMinor: 250000),
        _record('b', merchant: 'Careem', amountMinor: 45000),
      ],
    );

    expect(find.text('Daraz'), findsOneWidget);
    expect(find.text('Careem'), findsOneWidget);
    expect(find.textContaining('No SMS forwarded yet'), findsNothing);
  });

  testWidgets('a failed page says so and offers Retry', (tester) async {
    final repository = await pump(tester, failure: const NetworkFailure());

    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    final before = repository.pagesAsked;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();
    expect(repository.pagesAsked, before + 1);
  });

  testWidgets('Refresh asks for the first page again', (tester) async {
    final repository = await pump(
      tester,
      records: [_record('a', merchant: 'Daraz', amountMinor: 250000)],
    );

    final before = repository.pagesAsked;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    await tester.pump();

    expect(repository.pagesAsked, before + 1);
  });

  testWidgets('a small phone at a 2x font does not overflow', (tester) async {
    await pump(
      tester,
      records: [_record('a', merchant: 'Daraz', amountMinor: 250000)],
      textScale: 2.0,
      size: smallPhone,
    );

    expectNoOverflow(tester);
  });

  testWidgets('it reads in light mode too', (tester) async {
    await pump(
      tester,
      records: [_record('a', merchant: 'Daraz', amountMinor: 250000)],
      brightness: Brightness.light,
    );

    expect(find.text('Daraz'), findsOneWidget);
    expectNoOverflow(tester);
  });
}
