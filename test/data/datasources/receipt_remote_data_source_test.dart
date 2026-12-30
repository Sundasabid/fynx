import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/data/datasources/receipt_image_cache.dart';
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
        FakeApiServer.ok({
          'items': [row()],
          'nextCursor': 'more',
        }),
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

  group('the photo', () {
    test('is uploaded as multipart and answered with a reference', () async {
      final photo = File(
        '${Directory.systemTemp.createTempSync('fynx-scan').path}/r.jpg',
      )..writeAsBytesSync(List<int>.filled(2048, 7));
      addTearDown(() => photo.parent.deleteSync(recursive: true));

      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({'url': 'receipts/images/abc.jpg'}),
        ])).client,
      );

      final reference = await source.uploadImage(photo.path);

      expect(reference, 'receipts/images/abc.jpg');
      expect(server.lastCall.method, 'POST');
      expect(server.lastCall.path, '/receipts/images');
      // Multipart, not base64: base64 would put a third more of the user's
      // mobile data on the wire for the same photo.
      expect(server.lastCall.body, isA<FormData>());
    });

    test('an upload answered without a reference is a ServerFailure', () async {
      final photo = File(
        '${Directory.systemTemp.createTempSync('fynx-scan').path}/r.jpg',
      )..writeAsBytesSync(List<int>.filled(2048, 7));
      addTearDown(() => photo.parent.deleteSync(recursive: true));

      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({'stored': true}),
        ])).client,
      );

      await expectLater(
        source.uploadImage(photo.path),
        throwsA(isA<ServerFailure>()),
      );
    });

    test('is read back as bytes, not through the envelope', () async {
      // The route answers with a JPEG, which has nowhere to put `success`.
      final r = repo([
        FakeApiServer.bytes(const [0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]),
      ]);

      final bytes = _value(await r.readReceiptImage('receipts/images/a.jpg'));

      expect(bytes, [0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
      expect(server.lastCall.path, '/receipts/images/a.jpg');
    });

    test('a photo the server no longer has comes back as a Failure', () async {
      final r = repo([FakeApiServer.fail(404)]);

      final failure = _failure(
        await r.readReceiptImage('receipts/images/gone.jpg'),
      );

      expect(failure, isA<NotFoundFailure>());
    });

    test('is fetched once, however many screens ask for it', () async {
      // One reply, two reads. The gallery's thumbnail and the detail
      // screen's hero image are the same picture; the second used to be a
      // second download because the cache lived in the widget, so each
      // screen's own ReceiptPhoto state started empty (audit H11).
      final r = repo([
        FakeApiServer.bytes(const [1, 2, 3, 4]),
      ]);

      final first = _value(await r.readReceiptImage('receipts/images/a.jpg'));
      final second = _value(await r.readReceiptImage('receipts/images/a.jpg'));

      expect(first, [1, 2, 3, 4]);
      expect(second, [1, 2, 3, 4]);
      expect(server.calls, hasLength(1));
    });

    test('a failed read is not remembered as an answer', () async {
      final r = repo([
        FakeApiServer.fail(503),
        FakeApiServer.bytes(const [9, 9]),
      ]);

      expect(
        _failure(await r.readReceiptImage('receipts/images/a.jpg')),
        isA<ServerFailure>(),
      );
      // Pulling down to refresh after the server came back has to try again,
      // so only bytes are cached, never a failure.
      expect(_value(await r.readReceiptImage('receipts/images/a.jpg')), [9, 9]);
      expect(server.calls, hasLength(2));
    });

    test('one account\'s photos are not served to the next', () async {
      final cache = ReceiptImageCache();
      server = FakeApiServer.replying([
        FakeApiServer.bytes(const [1, 2, 3, 4]),
        FakeApiServer.bytes(const [5, 6, 7, 8]),
      ]);
      final r = ApiReceiptRepository(
        ReceiptRemoteDataSource(server.client),
        images: cache,
      );

      _value(await r.readReceiptImage('receipts/images/a.jpg'));
      // What di.dart does when the session ends: a receipt photo is a record
      // of what someone bought (CLAUDE.md §4).
      cache.clear();
      final after = _value(await r.readReceiptImage('receipts/images/a.jpg'));

      expect(after, [5, 6, 7, 8]);
      expect(server.calls, hasLength(2));
    });
  });

  group('AI extraction', () {
    test(
      'an image the phone no longer has fails as a Failure, not a throw',
      () async {
        final r = repo([
          FakeApiServer.ok({'url': 'https://cdn.test/u/1.jpg'}),
        ]);

        final failure = _failure(
          await r.scanReceipt('/tmp/does-not-exist.jpg'),
        );

        // A path that has gone — cache cleared between picking and scanning —
        // must come back as a Failure with something sayable on it, not as a
        // filesystem exception escaping the data layer.
        expect(failure.userMessage, isNotEmpty);
        expect(failure.userMessage, isNot(contains('/tmp/')));
      },
    );

    test(
      'a photo of something that is not a receipt asks for another',
      () async {
        final source = ReceiptRemoteDataSource(
          (server = FakeApiServer.replying([
            FakeApiServer.ok({'status': 'notATransaction'}),
          ])).client,
        );

        Object? thrown;
        try {
          await source.extractDetails('receipts/images/u1.jpg');
        } catch (error) {
          thrown = error;
        }

        // Not a server error: the request worked, the photo was a menu.
        expect(thrown, isA<ValidationFailure>());
        expect((thrown! as ValidationFailure).userMessage, contains('receipt'));
      },
    );

    test(
      'a rejected extraction keeps the reasons out of what is shown',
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
          await source.extractDetails('receipts/images/u1.jpg');
        } catch (error) {
          thrown = error;
        }

        final failure = thrown! as ValidationFailure;
        expect(failure.debugDetail, contains('Yacht'));
        expect(failure.userMessage, isNot(contains('Yacht')));
      },
    );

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

      final record = await source.extractDetails('receipts/images/u1.jpg');

      expect(record.amountMinor, 125050);
      expect(record.merchant, 'Imtiaz');
      expect(record.category, 'Grocery');
      expect(record.dateTime, DateTime.utc(2026, 12, 24, 9, 30).toLocal());
      // The reference travels back out with the record, because the screen
      // needs both: the fields to show, and the reference to save.
      expect(record.imageReference, 'receipts/images/u1.jpg');
      // Sent by reference, not by re-uploading the photo for every read.
      expect(server.lastCall.json, {'imageUrl': 'receipts/images/u1.jpg'});
    });

    test('a record missing an amount or a date fails the read', () async {
      // Promised on an `extracted` answer, so a missing one means the wire
      // format moved — worth failing, rather than a zero in the amount field
      // that someone then confirms.
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({
            'status': 'extracted',
            'record': {'merchant': 'Imtiaz', 'category': 'Grocery'},
          }),
        ])).client,
      );

      await expectLater(
        source.extractDetails('receipts/images/u1.jpg'),
        throwsA(isA<ServerFailure>()),
      );
    });

    test('the categories are not sent — the server owns that list', () async {
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({
            'status': 'extracted',
            'record': {
              'amountMinor': 1,
              'dateTime': '2026-12-24T09:30:00.000Z',
            },
          }),
        ])).client,
      );

      await source.extractDetails('receipts/images/u1.jpg');

      expect(server.lastCall.json.keys, ['imageUrl']);
    });

    test('an upload with no url in the answer is a ServerFailure', () async {
      final source = ReceiptRemoteDataSource(
        (server = FakeApiServer.replying([
          FakeApiServer.ok({'status': 'wondering'}),
        ])).client,
      );

      await expectLater(
        source.extractDetails('receipts/images/u1.jpg'),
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
