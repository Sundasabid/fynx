// Audit reference: AUDIT_REPORT.md — H29 (exporting a week of history fetched
// six months of it, and a failed export threw its own cause away), M9 and H8.
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/core/widgets/penny_primary_button.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/transaction/transaction_range_cubit.dart';
import 'package:penny/presentation/pages/export/export_page.dart';
import 'package:penny/presentation/pages/export/widgets/export_parts.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

/// Records the window each export asks for.
class _FakeRepository implements TransactionRepository {
  _FakeRepository({this.failure});

  final Failure? failure;
  final List<({DateTime from, DateTime to})> windowsSeen = [];

  @override
  Future<Result<List<TransactionEntity>>> getTransactionsBetween({
    required DateTime from,
    required DateTime to,
    bool? isIncome,
    int limit = kBoundedCollectionLimit,
  }) async {
    windowsSeen.add((from: from, to: to));
    final error = failure;
    if (error != null) return Err(error);
    return const Ok(<TransactionEntity>[]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} is not used here');
}

void main() {
  Future<_FakeRepository> pump(
    WidgetTester tester, {
    ExportDataset dataset = ExportDataset.history,
    Failure? failure,
    double textScale = 1.0,
    Size size = const Size(390, 1000),
    Brightness brightness = Brightness.dark,
  }) async {
    final repository = _FakeRepository(failure: failure);
    final auth = signedInAccount();
    addTearDown(auth.close);

    await pumpScreen(
      tester,
      BlocProvider<TransactionRangeCubit>(
        create: (_) => TransactionRangeCubit(repository: repository),
        child: ExportView(initialDataset: dataset),
      ),
      aboveNavigator: (app) =>
          BlocProvider<AuthBloc>.value(value: auth, child: app),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    await tester.pump();
    return repository;
  }

  /// By widget, not by label: the app bar's title is "Export" too.
  Future<void> tapExport(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(PennyPrimaryButton));
    await tester.pump();
    await tester.tap(find.byType(PennyPrimaryButton), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('what it asks the server for', () {
    testWidgets('a history export asks for the picked range and no more', (
      tester,
    ) async {
      final repository = await pump(tester);

      await tapExport(tester);

      expect(repository.windowsSeen, hasLength(1));
      final asked = repository.windowsSeen.single;
      final now = DateTime.now();
      // This month, which is what the screen opens with — not the six months
      // the analytics sheet needs (audit H29).
      expect(asked.from, DateTime(now.year, now.month, 1));
      expect(asked.to, DateTime(now.year, now.month + 1, 0));
    });

    testWidgets('an analytics export asks for the six months it charts', (
      tester,
    ) async {
      final repository = await pump(tester, dataset: ExportDataset.analytics);

      await tapExport(tester);

      final asked = repository.windowsSeen.single;
      final now = DateTime.now();
      expect(asked.from, DateTime(now.year, now.month - 5, 1));
    });

    testWidgets('switching to analytics widens the window', (tester) async {
      final repository = await pump(tester);

      await tester.tap(find.text('Analytics Summary'));
      await tester.pump();
      await tapExport(tester);

      final now = DateTime.now();
      expect(
        repository.windowsSeen.single.from,
        DateTime(now.year, now.month - 5, 1),
      );
    });
  });

  group('when it cannot', () {
    testWidgets('a failed fetch is said in the app\'s own words', (
      tester,
    ) async {
      await pump(tester, failure: const NetworkFailure());

      await tapExport(tester);

      expect(find.text(const NetworkFailure().userMessage), findsOneWidget);
    });

    testWidgets('the button comes back after a failure', (tester) async {
      await pump(tester, failure: const NetworkFailure());

      await tapExport(tester);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Export'), findsWidgets);
    });
  });

  group('the form', () {
    testWidgets('the two datasets read as a radio group', (tester) async {
      await pump(tester);
      final handle = tester.ensureSemantics();

      final nodes = tester
          .widgetList<ExportDatasetOption>(find.byType(ExportDatasetOption))
          .length;
      expect(nodes, 2);

      final history = tester.getSemantics(
        find.byType(ExportDatasetOption).first,
      );
      expect(history.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(history.flagsCollection.isSelected, Tristate.isTrue);

      handle.dispose();
    });

    testWidgets('the date range is a labelled button', (tester) async {
      await pump(tester);
      final handle = tester.ensureSemantics();

      final node = tester.getSemantics(find.byType(ExportRangeField));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.label, startsWith('Date range,'));

      handle.dispose();
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(tester, textScale: 2.0, size: smallPhone);
      await tester.pump();

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      await pump(tester, brightness: Brightness.light);
      await tester.pump();

      expectNoOverflow(tester);
    });
  });
}
