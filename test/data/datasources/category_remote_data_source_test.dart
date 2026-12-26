import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/data/datasources/category_remote_data_source.dart';
import 'package:penny/data/repositories/api_category_repository.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/domain/repositories/category_repository.dart';

import 'fake_api_server.dart';

void main() {
  late FakeApiServer server;
  late CategoryRemoteDataSource remote;
  late CategoryRepository repository;

  void serve(List<ApiReply> replies) {
    server = FakeApiServer.replying(replies);
    remote = CategoryRemoteDataSource(server.client);
    repository = ApiCategoryRepository(remote);
  }

  tearDown(() async => remote.dispose());

  Map<String, Object?> row({
    String id = 'cat_groceries',
    String name = 'Groceries',
    String type = 'expense',
    bool isDefault = true,
  }) => {
    'id': id,
    'name': name,
    'iconCodePoint': '0xe586',
    'colorHex': '0xFF4CAF50',
    'type': type,
    'isDefault': isDefault,
  };

  test('the stream delivers the list on listen', () async {
    serve([
      FakeApiServer.ok([row(), row(id: 'cat_salary', type: 'income')]),
    ]);

    final first = await repository.getCategories().first;

    expect(first.map((c) => c.name), ['Groceries', 'Groceries']);
    expect(first.last.type, CategoryType.income);
    expect(server.lastCall.query['limit'], 200);
  });

  test('a write refetches and pushes the new list to the screen', () async {
    serve([
      FakeApiServer.ok([row()]),
      FakeApiServer.ok(null), // the POST
      FakeApiServer.ok([row(), row(id: 'cat_pets', name: 'Pets')]), // refetch
    ]);

    final seen = <int>[];
    final sub = repository.getCategories().listen((l) => seen.add(l.length));
    await Future<void>.delayed(Duration.zero);

    await repository.addCategory(
      const CategoryEntity(
        id: 'cat_pets',
        name: 'Pets',
        iconCodePoint: '0xe586',
        colorHex: '0xFF4CAF50',
        type: CategoryType.expense,
      ),
    );
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    // Firestore pushed a snapshot after a write for free; over HTTP the data
    // source has to refetch, and the screen must still update without being
    // told to reload.
    expect(seen, [1, 2]);
    expect(server.calls.map((c) => c.method), ['GET', 'POST', 'GET']);
  });

  test('two screens opening at once make one request', () async {
    serve([
      FakeApiServer.ok([row()]),
    ]);

    await Future.wait([
      repository.getCategories().first,
      repository.getCategories().first,
    ]);

    // The list is small, but a duplicate request per screen is the habit
    // that makes a dashboard fire a dozen (CLAUDE.md §1).
    expect(server.calls.length, 1);
  });

  test(
    'a later screen is given the cached list rather than a blank one',
    () async {
      serve([
        FakeApiServer.ok([row()]),
      ]);

      await repository.getCategories().first;
      final second = await repository.getCategories().first;

      expect(second.single.name, 'Groceries');
    },
  );

  test('a stream failure arrives as a Failure, not a DioException', () async {
    serve([FakeApiServer.fail(500)]);

    await expectLater(
      repository.getCategories(),
      emitsError(isA<ServerFailure>()),
    );
  });

  test('a type the app does not know fails the read', () async {
    serve([
      FakeApiServer.ok([row(type: 'wishes')]),
    ]);

    // Filing an income category under expenses would wreck every total on
    // the dashboard, with nothing on screen to show why.
    await expectLater(
      repository.getCategories(),
      emitsError(isA<ServerFailure>()),
    );
  });

  test('resetting puts the account back to the defaults', () async {
    serve([
      FakeApiServer.ok(null), // the reset
      FakeApiServer.ok([row()]), // the refetch behind it
    ]);

    final result = await repository.resetToDefaults();

    expect(result, isA<Ok<void>>());
    expect(server.calls.first.method, 'POST');
    expect(server.calls.first.path, '/categories/reset');
  });

  test('editing and deleting address the category by id', () async {
    // Every write is followed by a refetch, so each one costs two calls.
    serve([
      FakeApiServer.ok(null),
      FakeApiServer.ok([row()]),
    ]);

    await repository.updateCategory(
      const CategoryEntity(
        id: 'cat_pets',
        name: 'Pets',
        iconCodePoint: '0xe586',
        colorHex: '0xFF4CAF50',
        type: CategoryType.expense,
      ),
    );
    expect(server.calls.first.method, 'PATCH');
    expect(server.calls.first.path, '/categories/cat_pets');

    await repository.deleteCategory('cat_pets');
    final deletion = server.calls.firstWhere((c) => c.method == 'DELETE');
    expect(deletion.path, '/categories/cat_pets');
  });

  test('a duplicate name is a ConflictFailure the form can read', () async {
    serve([FakeApiServer.fail(409)]);

    final result = await repository.addCategory(
      const CategoryEntity(
        id: 'cat_dupe',
        name: 'Groceries',
        iconCodePoint: '0xe586',
        colorHex: '0xFF4CAF50',
        type: CategoryType.expense,
      ),
    );

    expect(_failure(result), isA<ConflictFailure>());
  });
}

Failure _failure(Result<Object?> result) => switch (result) {
  Ok(:final value) => throw StateError('expected Err, got $value'),
  Err(:final failure) => failure,
};
