import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/data/datasources/budget_remote_data_source.dart';
import 'package:penny/data/repositories/api_budget_repository.dart';
import 'package:penny/domain/entities/budget.dart';
import 'package:penny/domain/repositories/budget_repository.dart';

import 'fake_api_server.dart';

void main() {
  late FakeApiServer server;
  late BudgetRepository repository;

  void serve(List<ApiReply> replies) {
    server = FakeApiServer.replying(replies);
    repository = ApiBudgetRepository(BudgetRemoteDataSource(server.client));
  }

  Map<String, Object?> row({
    String id = 'b1',
    String category = 'Grocery',
    int limitMinor = 2000000,
    int spentMinor = 1250050,
    String period = 'Monthly',
  }) => {
    'id': id,
    'category': category,
    'limitMinor': limitMinor,
    'spentMinor': spentMinor,
    'period': period,
  };

  test('the list is bounded, never an open read', () async {
    serve([
      FakeApiServer.ok([row()]),
    ]);

    await repository.getBudgets();

    // Budgets are not paginated — a person has a handful — but the cap is
    // still sent so the read cannot grow without limit (audit C1).
    expect(server.lastCall.query['limit'], 200);
  });

  test('limit and spent arrive as paise and the rest is derived', () async {
    serve([
      FakeApiServer.ok([row(limitMinor: 2000000, spentMinor: 1800000)]),
    ]);

    final budget = _value(await repository.getBudgets()).single;

    expect(budget.limitMinor, 2000000);
    expect(budget.spentMinor, 1800000);
    // Derived by the entity, not sent by the server: one source per fact.
    expect(budget.remainingMinor, 200000);
    expect(budget.isApproaching, isTrue);
    expect(budget.isExceeded, isFalse);
  });

  test('saving is an upsert on the app\'s own id', () async {
    serve([FakeApiServer.ok(null)]);

    await repository.saveBudget(
      const BudgetEntity(
        id: 'b1',
        category: 'Grocery',
        limitMinor: 2000000,
        spentMinor: 0,
      ),
    );

    final call = server.lastCall;
    expect(call.method, 'PUT');
    expect(call.path, '/budgets/b1');
    expect(call.json['limitMinor'], 2000000);
    // Not on the wire: the entity computes them from limit and spent.
    expect(call.json.containsKey('remainingMinor'), isFalse);
    expect(call.json.containsKey('progress'), isFalse);
  });

  test('spent is set to an absolute figure, never nudged by a delta', () async {
    serve([FakeApiServer.ok(null)]);

    await repository.updateSpentAmount('Grocery', 1250050);

    final call = server.lastCall;
    expect(call.method, 'PATCH');
    expect(call.path, '/budgets/by-category/Grocery/spent');
    // An increment drifts the moment one is applied twice or lost, and
    // nothing reconciles a budget against the ledger afterwards.
    expect(call.json, {'spentMinor': 1250050});
  });

  test(
    'a category with a slash or a space still addresses one budget',
    () async {
      serve([FakeApiServer.ok(null)]);

      await repository.updateSpentAmount('Food / Dining', 100);

      // Unescaped, this would read as a nested route and 404.
      expect(
        server.lastCall.path,
        '/budgets/by-category/Food%20%2F%20Dining/spent',
      );
    },
  );

  test('deleting addresses the budget by id', () async {
    serve([FakeApiServer.ok(null)]);

    await repository.deleteBudget('b1');

    expect(server.lastCall.method, 'DELETE');
    expect(server.lastCall.path, '/budgets/b1');
  });

  test('a failure comes back as a Failure, never an exception', () async {
    serve([FakeApiServer.fail(404)]);

    final result = await repository.deleteBudget('gone');

    expect(_failure(result), isA<NotFoundFailure>());
  });
}

T _value<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final failure) => throw StateError('expected Ok, got $failure'),
};

Failure _failure(Result<Object?> result) => switch (result) {
  Ok(:final value) => throw StateError('expected Err, got $value'),
  Err(:final failure) => failure,
};
