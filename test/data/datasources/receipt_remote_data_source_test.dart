import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/data/datasources/receipt_remote_data_source.dart';
import 'package:penny/data/repositories/api_receipt_repository.dart';
import 'package:penny/domain/entities/receipt.dart';

import 'fake_api_server.dart';

void main() {
  late FakeApiServer server;

  ApiReceiptRepository repo(List<ApiReply> replies) {
    server = FakeApiServer.replying(replies);
    return ApiReceiptRepository(ReceiptRemoteDataSource(server.client));
  }

  Map<String, Object?> row({
    String id = 'r1',
    int amountMinor = 125050,
    String imagePath = 'https://cdn.test/receipts/r1.jpg',
  }) => {
    'id': id,
    'imagePath': imagePath,
    'merchantName': 'Imtiaz',
    'amountMinor': amountMinor,
    'category': 'Grocery',
    'dateTime': '2026-12-24T09:30:00.000Z',
  };

  group('the record', () {
    test('a page reads the total in paise and the date as UTC', () async {
      final r = repo([
        FakeApiServer.ok({'items': [row()], 'nextCursor': 'more'}),
      ]);

      final page = _value(await r.getReceiptPage(PageRequest()));

      expect(page.items.single.amountMinor, 125050);
      expect(page.items.single.dateTime.isUtc, isTrue);
      expect(page.hasNextPage, isTrue);
    });

    test('the detail route is reached by id, so a deep link works', () async {
      final r = repo([FakeApiServer.ok(row())]);

      final receipt = _value(await r.getReceiptById('r1'));

      expect(server.lastCall.path, '/receipts/r1');
      expect(receipt!.merchantName, 'Imtiaz');
    });

    test('a receipt that is not there is Ok(null), not an error', () async {
      final r = repo([FakeApiServer.ok(null)]);

      expect(_value(await r.getReceiptById('gone')), isNull);
    });

    test('a 404 on the detail route is still a NotFoundFailure', () async {
      final r = repo([FakeApiServer.fail(404)]);

      // Ok(null) is "the server says there is no such row"; a 404 is the
      // route itself failing, and the screen should say so differently.
      expect(_failure(await r.getReceiptById('gone')), isA<NotFoundFailure>());
    });

    test('saving and deleting address the receipt by id', () async {
      final saver = repo([FakeApiServer.ok(null)]);
      await saver.saveReceipt(
        ReceiptEntity(
          id: 'r1',
          imagePath: 'https://cdn.test/receipts/r1.jpg',
          merchantName: 'Imtiaz',
          amountMinor: 125050,
          category: 'Grocery',
          dateTime: DateTime.utc(2026, 12, 24, 9, 30),
        ),
      );
      expect(server.lastCall.method, 'POST');
      expect(server.lastCall.json['amountMinor'], 125050);

      final deleter = repo([FakeApiServer.ok(null)]);
      await deleter.deleteReceipt('r1');
      expect(server.lastCall.method, 'DELETE');
      expect(server.lastCall.path, '/receipts/r1');
    });
  });

  group('AI extraction', () {
    test('an image the phone no longer has fails as a Failure, not a throw',
        () async {
      final r = repo([FakeApiServer.ok({'url': 'https://cdn.test/u/1.jpg'})]);

      final failure = _failure(
        await r.extractDetailsWithAI('/tmp/does-not-exist.jpg', const []),
      );

      // A path that has gone — cache cleared between picking and scanning —
      // must come back as a Failure with something sayable on it, not as a
      // filesystem exception escaping the data layer.
      expect(failure.userMessage, isNotEmpty);
      expect(failure.userMessage, isNot(contains('/tmp/')));
    });

    test('a photo of something that is not a receipt asks for another',
        () async {
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({'status': 'notATransaction'}),
        ])).client,
      );

      Object? thrown;
      try {
        await source.extractDetails('https://cdn.test/u/1.jpg');
      } catch (error) {
        thrown = error;
      }

      // Not a server error: the request worked, the photo was a menu.
      expect(thrown, isA<ValidationFailure>());
      expect(
        (thrown! as ValidationFailure).userMessage,
        contains('receipt'),
      );
    });

    test('a rejected extraction keeps the reasons out of what is shown',
        () async {
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({
            'status': 'rejected',
            'problems': ['category "Yacht" is not one of this user\'s'],
          }),
        ])).client,
      );

      Object? thrown;
      try {
        await source.extractDetails('https://cdn.test/u/1.jpg');
      } catch (error) {
        thrown = error;
      }

      final failure = thrown! as ValidationFailure;
      expect(failure.debugDetail, contains('Yacht'));
      expect(failure.userMessage, isNot(contains('Yacht')));
    });

    test('an extracted record comes back validated by the server', () async {
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({
            'status': 'extracted',
            'record': {
              'merchant': 'Imtiaz',
              'category': 'Grocery',
              'amountMinor': 125050,
              'dateTime': '2026-12-24T09:30:00.000Z',
              'isIncome': false,
            },
          }),
        ])).client,
      );

      final record = await source.extractDetails('https://cdn.test/u/1.jpg');

      expect(record['amountMinor'], 125050);
      // Sent by url, not by re-uploading the image for every read.
      expect(server.lastCall.json, {'imageUrl': 'https://cdn.test/u/1.jpg'});
    });

    test('the categories are not sent — the server owns that list', () async {
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({'status': 'extracted', 'record': <String, Object?>{}}),
        ])).client,
      );

      await source.extractDetails('https://cdn.test/u/1.jpg');

      expect(server.lastCall.json.keys, ['imageUrl']);
    });

    test('an upload with no url in the answer is a ServerFailure', () async {
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({'status': 'wondering'}),
        ])).client,
      );

      await expectLater(
        source.extractDetails('https://cdn.test/u/1.jpg'),
        throwsA(isA<ServerFailure>()),
      );
    });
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
