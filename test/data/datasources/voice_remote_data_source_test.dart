import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/data/datasources/voice_remote_data_source.dart';
import 'package:penny/data/models/voice/extracted_transaction.dart';

import 'fake_api_server.dart';

/// The voice path used to run through a Supabase function; it now runs
/// through our own server. These tests pin the parts the user feels: that a
/// recording the app knows is unusable never leaves the phone, and that each
/// of the server's three answers turns into something a screen can show.
void main() {
  /// A payload that passes the client-side size check.
  final audio = List<int>.filled(2048, 7);

  Map<String, Object?> heard({
    Object? amountMinor = 50000,
    Object? category = 'Dining',
    Object? dateTime,
    Object? merchant = 'Student Biryani',
  }) => {
    'status': 'extracted',
    'record': {
      'transcript': 'paanch sou ka khana khaya',
      'amountMinor': amountMinor,
      'merchant': merchant,
      'category': category,
      'paymentMethod': 'easypaisa',
      'dateTime': dateTime,
      'isIncome': false,
      'notes': null,
      'confidence': 0.9,
    },
  };

  FakeApiServer serving(Map<String, Object?> data) =>
      FakeApiServer.replying([FakeApiServer.ok(data)]);

  Future<ExtractedTransaction> extractFrom(FakeApiServer server) =>
      VoiceRemoteDataSource(
        server.client,
      ).extract(audioBytes: audio, mimeType: 'audio/aac');

  test('sends the recording base64-encoded, with its format', () async {
    final server = serving(heard());

    await extractFrom(server);

    final call = server.calls.single;
    expect(call.method, 'POST');
    expect(call.path, '/ai/voice/extract');
    expect(call.json['audio'], base64Encode(audio));
    expect(call.json['mimeType'], 'audio/aac');
  });

  test(
    'reads what was heard, amount in paise and date in local time',
    () async {
      final result = await extractFrom(
        serving(heard(dateTime: '2026-12-20T10:00:00.000Z')),
      );

      expect(result.amountMinor, 50000);
      expect(result.merchant, 'Student Biryani');
      expect(result.categoryGuess, 'Dining');
      expect(result.paymentMethodGuess, 'easypaisa');
      expect(result.confidence, 0.9);
      expect(result.isIncome, isFalse);
      expect(result.dateTime, DateTime.utc(2026, 12, 20, 10).toLocal());
    },
  );

  test('a date nobody mentioned comes back null, not as today', () async {
    // The screen defaults to today itself. A null here is the honest answer
    // and keeps that decision in one place.
    final result = await extractFrom(serving(heard()));

    expect(result.dateTime, isNull);
  });

  test(
    'a category the user does not have comes back null, not invented',
    () async {
      final result = await extractFrom(serving(heard(category: null)));

      expect(result.categoryGuess, isNull);
    },
  );

  test(
    'an amount that is not a whole number of paise fails the read',
    () async {
      // Rather than showing 0, or a blank the person confirms without noticing.
      final server = serving(heard(amountMinor: 12.5));

      expect(() => extractFrom(server), throwsA(isA<ServerFailure>()));
    },
  );

  test('"not a transaction" is a message, not an error state', () async {
    await expectLater(
      extractFrom(serving({'status': 'notATransaction'})),
      throwsA(
        isA<ValidationFailure>().having(
          (f) => f.message,
          'message',
          contains("didn't catch a transaction"),
        ),
      ),
    );
  });

  test('a rejection says so without repeating the server\'s reasons', () async {
    await expectLater(
      extractFrom(
        serving({
          'status': 'rejected',
          'problems': ['The amount could not be read.'],
        }),
      ),
      throwsA(
        isA<ValidationFailure>().having(
          (f) => f.message,
          'message',
          "We couldn't make out the details. Try saying it again.",
        ),
      ),
    );
  });

  test('a status the app does not know fails rather than showing nothing', () {
    final server = serving({'status': 'maybe'});

    expect(() => extractFrom(server), throwsA(isA<ServerFailure>()));
  });

  group('refuses before spending the upload', () {
    test('an empty recording', () {
      final server = serving(heard());

      expect(
        () => VoiceRemoteDataSource(
          server.client,
        ).extract(audioBytes: const [], mimeType: 'audio/aac'),
        throwsA(isA<ValidationFailure>()),
      );
      expect(server.calls, isEmpty);
    });

    test(
      'one past the size cap, so nothing goes up someone\'s mobile data',
      () {
        final server = serving(heard());
        final tooBig = List<int>.filled(
          VoiceRemoteDataSource.maxAudioBytes + 1,
          0,
        );

        expect(
          () => VoiceRemoteDataSource(
            server.client,
          ).extract(audioBytes: tooBig, mimeType: 'audio/aac'),
          throwsA(isA<ValidationFailure>()),
        );
        expect(server.calls, isEmpty);
      },
    );
  });
}
