import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/data/datasources/copilot_remote_data_source.dart';
import 'package:penny/data/datasources/credit_score_remote_data_source.dart';
import 'package:penny/data/datasources/forwarded_sms_remote_data_source.dart';
import 'package:penny/data/repositories/api_copilot_repository.dart';
import 'package:penny/data/repositories/api_credit_score_repository.dart';
import 'package:penny/data/repositories/api_forwarded_sms_repository.dart';
import 'package:penny/domain/entities/credit_score.dart';
import 'package:penny/domain/entities/forwarded_sms.dart';
import 'package:penny/domain/entities/penny_challenge.dart';
import 'package:penny/domain/entities/planned_purchase.dart';

import 'fake_api_server.dart';

void main() {
  late FakeApiServer server;

  FakeApiServer serving(List<ApiReply> replies) =>
      server = FakeApiServer.replying(replies);

  group('forwarded SMS', () {
    ApiForwardedSmsRepository repo(List<ApiReply> replies) =>
        ApiForwardedSmsRepository(
          ForwardedSmsRemoteDataSource(serving(replies).client),
        );

    test('a parsed message keeps its amount in paise', () async {
      final r = repo([
        FakeApiServer.ok({
          'items': [
            {
              'id': 'sms1',
              'rawText': 'Debit of PKR 1,250.50 at IMTIAZ',
              'status': 'parsed',
              'merchantName': 'Imtiaz',
              'amountMinor': 125050,
              'category': 'Grocery',
              'isIncome': false,
              'dateTime': '2026-12-24T09:30:00.000Z',
              'transactionId': 'tx1',
            },
          ],
          'nextCursor': null,
        }),
      ]);

      final page = _value(await r.getForwardedSmsPage(PageRequest()));

      expect(page.items.single.amountMinor, 125050);
      expect(page.items.single.status, ForwardedSmsStatus.parsed);
    });

    test('notTransaction and failed are kept apart', () async {
      final r = repo([
        FakeApiServer.ok({
          'items': [
            {
              'id': 's1',
              'rawText': 'Sale! 50% off',
              'status': 'notTransaction',
              'dateTime': '2026-12-24T09:30:00.000Z',
            },
            {
              'id': 's2',
              'rawText': 'something the parser choked on',
              'status': 'failed',
              'dateTime': '2026-12-24T09:30:00.000Z',
            },
          ],
          'nextCursor': null,
        }),
      ]);

      final page = _value(await r.getForwardedSmsPage(PageRequest()));

      // One is an advert; the other is worth retrying. Collapsing them would
      // hide every parser failure behind "not a transaction".
      expect(page.items.map((e) => e.status), [
        ForwardedSmsStatus.notTransaction,
        ForwardedSmsStatus.failed,
      ]);
    });

    test('an advert is a normal outcome, not an error', () async {
      final r = repo([
        FakeApiServer.ok({'status': 'notATransaction'}),
      ]);

      final result = await r.parseWithAI('Sale! 50% off');

      expect(_value(result), isNull);
    });

    test(
      'an extracted record comes back with server-validated fields',
      () async {
        final r = repo([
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
        ]);

        final record = _value(await r.parseWithAI('Debit of PKR 1,250.50'));

        // Typed, and in the keys the API actually sends. Both callers used to
        // read `merchantName`, `amount` and `date` off a raw map, none of
        // which exist, so every field came back null.
        expect(record!.merchant, 'Imtiaz');
        expect(record.category, 'Grocery');
        expect(record.amountMinor, 125050);
        expect(record.isIncome, isFalse);
        expect(record.dateTime, DateTime.utc(2026, 12, 24, 9, 30));
      },
    );

    test('a record missing its fields is a server problem, not a zero', () async {
      final r = repo([
        FakeApiServer.ok({
          'status': 'extracted',
          // The shape both callers used to assume: merchantName/amount/date.
          'record': {
            'merchantName': 'Imtiaz',
            'amount': 1250.5,
            'date': '2026-12-24',
          },
        }),
      ]);

      // A default merchant of "Unknown" and an amount of zero would have put a
      // wrong transaction in someone's ledger rather than reporting the break.
      expect(_failure(await r.parseWithAI('text')), isA<ServerFailure>());
    });

    test('the categories are not sent — the server owns that list', () async {
      final r = repo([
        FakeApiServer.ok({'status': 'notATransaction'}),
      ]);

      await r.parseWithAI('text');

      // The server reads this user's own categories and clamps to them, so a
      // client cannot widen what the model is allowed to pick (audit H4).
      final body = server.calls.single.json;
      expect(body.keys, ['rawText']);
    });

    test(
      'a refused parse tells the user nothing of the model\'s reasons',
      () async {
        final r = repo([
          FakeApiServer.ok({
            'status': 'rejected',
            'problems': ['amount 0 is not greater than zero'],
          }),
        ]);

        final failure = _failure(await r.parseWithAI('text'));

        expect(failure, isA<ValidationFailure>());
        expect(failure.debugDetail, contains('not greater than zero'));
        expect(failure.userMessage, isNot(contains('zero')));
      },
    );

    test('a parse status the app does not know is a ServerFailure', () async {
      final r = repo([
        FakeApiServer.ok({'status': 'pondering'}),
      ]);

      expect(_failure(await r.parseWithAI('text')), isA<ServerFailure>());
    });
  });

  group('co-pilot', () {
    ApiCopilotRepository repo(List<ApiReply> replies) =>
        ApiCopilotRepository(CopilotRemoteDataSource(serving(replies).client));

    test(
      'a challenge write sends no isAccepted or isCompleted (audit H9)',
      () async {
        final r = repo([FakeApiServer.ok(null)]);

        await r.saveChallenge(
          PennyChallenge(
            id: 'ch1',
            title: 'No eating out',
            description: 'Skip restaurants this week',
            weekStart: DateTime.utc(2026, 12, 21),
            // Even when the entity in hand says both are true.
            isAccepted: true,
            isCompleted: true,
            savingsAmountMinor: 300000,
          ),
        );

        final body = server.calls.single.json;
        // They change only through POST /me/onyx-points, which makes the state
        // change and awards the points in one transaction. A client that could
        // set them could take the reward without doing the thing.
        expect(body.containsKey('isAccepted'), isFalse);
        expect(body.containsKey('isCompleted'), isFalse);
        expect(body.containsKey('completedAt'), isFalse);
        expect(body['savingsAmountMinor'], 300000);
      },
    );

    test('a challenge read does trust the server\'s flags', () async {
      final r = repo([
        FakeApiServer.ok([
          {
            'id': 'ch1',
            'title': 'No eating out',
            'description': 'Skip restaurants',
            'weekStart': '2026-12-21T00:00:00.000Z',
            'isAccepted': true,
            'isCompleted': true,
            'completedAt': '2026-12-24T09:30:00.000Z',
            'savingsAmountMinor': 300000,
          },
        ]),
      ]);

      final challenge = _value(await r.getChallenges()).single;

      expect(challenge.isCompleted, isTrue);
      expect(challenge.completedAt!.isUtc, isTrue);
    });

    test('a planned purchase never stores the screen\'s spinner', () async {
      final r = repo([FakeApiServer.ok(null)]);

      await r.savePlannedPurchase(
        PlannedPurchase(
          id: 'p1',
          name: 'Laptop',
          amountMinor: 25000000,
          targetDate: DateTime.utc(2027, 6),
          createdAt: DateTime.utc(2026, 12, 24),
          isAiLoading: true,
        ),
      );

      // Storing it would leave a purchase stuck loading for ever if the app
      // closed while the request was in flight.
      expect(server.calls.single.json.containsKey('isAiLoading'), isFalse);
      expect(server.calls.single.json['amountMinor'], 25000000);
    });

    test('both collections are capped', () async {
      final purchases = repo([FakeApiServer.ok([])]);
      await purchases.getPlannedPurchases();
      expect(server.lastCall.query['limit'], 200);

      final challenges = repo([FakeApiServer.ok([])]);
      await challenges.getChallenges();
      expect(server.lastCall.query['limit'], 200);
    });
  });

  group('credit score', () {
    ApiCreditScoreRepository repo(List<ApiReply> replies) =>
        ApiCreditScoreRepository(
          CreditScoreRemoteDataSource(serving(replies).client),
        );

    test('a snapshot upserts on its month key', () async {
      final r = repo([FakeApiServer.ok(null)]);

      await r.saveSnapshot(
        CreditScoreSnapshot(
          monthKey: '2026-12',
          overallScore: 712,
          savedAt: DateTime.utc(2026, 12, 24),
        ),
      );

      final call = server.lastCall;
      expect(call.method, 'PUT');
      // Recalculating a month must replace its snapshot, not add a second.
      expect(call.path, '/credit-score/snapshots/2026-12');
    });

    test('the history window is bounded', () async {
      final r = repo([FakeApiServer.ok([])]);

      await r.getRecentSnapshots(months: 5000);

      expect(server.lastCall.query['months'], 36);
    });

    test('consent records the score that was actually on screen', () async {
      final r = repo([FakeApiServer.ok(null)]);

      await r.saveReferralConsent(score: 712, band: 'Good');

      expect(server.lastCall.path, '/credit-score/referral-consent');
      expect(server.lastCall.json, {'score': 712, 'band': 'Good'});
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
