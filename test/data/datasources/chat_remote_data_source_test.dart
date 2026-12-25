import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/data/datasources/chat_remote_data_source.dart';
import 'package:penny/data/repositories/api_chat_repository.dart';
import 'package:penny/domain/entities/ai_action.dart';
import 'package:penny/domain/entities/chat_message.dart';
import 'package:penny/domain/entities/transaction.dart';

import 'fake_api_server.dart';

void main() {
  late FakeApiServer server;

  ApiChatRepository repo(List<ApiReply> replies) {
    server = FakeApiServer.replying(replies);
    return ApiChatRepository(ChatRemoteDataSource(server.client));
  }

  Map<String, Object?> session({
    String id = 'cs1',
    String title = 'Budget help',
    bool isPinned = false,
    String updatedAt = '2026-12-24T09:30:00.000Z',
  }) => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt,
    'isPinned': isPinned,
  };

  Map<String, Object?> turn(String role, String text) => {
    'role': role,
    'text': text,
    'timestamp': '2026-12-24T09:30:00.000Z',
  };

  group('the transcript', () {
    test('a session list carries no messages with it', () async {
      final r = repo([
        FakeApiServer.ok({
          'items': [session(), session(id: 'cs2')],
          'nextCursor': null,
        }),
      ]);

      final page = _value(await r.getSessionPage(PageRequest()));

      // A conversation can be thousands of turns; a list of conversations
      // must not pull any of them down (audit C1).
      expect(page.items.every((s) => s.messages.isEmpty), isTrue);
    });

    test('the server\'s order is kept, not re-sorted per page', () async {
      final r = repo([
        FakeApiServer.ok({
          'items': [
            session(id: 'unpinned', isPinned: false),
            session(id: 'pinned', isPinned: true),
          ],
          'nextCursor': 'more',
        }),
      ]);

      final page = _value(await r.getSessionPage(PageRequest()));

      // Sorting a fetched page is wrong across page boundaries: a pinned
      // session on page three would stay below an unpinned one on page one.
      // So the order arrives as the server sent it, odd-looking or not.
      expect(page.items.map((s) => s.id), ['unpinned', 'pinned']);
    });

    test('messages page oldest-first within the page', () async {
      final r = repo([
        FakeApiServer.ok({
          'items': [turn('user', 'hello'), turn('model', 'hi')],
          'nextCursor': 'older',
        }),
      ]);

      final page = _value(await r.getMessagePage('cs1', PageRequest()));

      expect(page.items.map((m) => m.role), [
        MessageRole.user,
        MessageRole.model,
      ]);
      expect(page.hasNextPage, isTrue);
      expect(server.lastCall.path, '/chat/sessions/cs1/messages');
    });

    test('a role the app does not know fails the read', () async {
      final r = repo([
        FakeApiServer.ok({
          'items': [turn('oracle', 'the end is nigh')],
          'nextCursor': null,
        }),
      ]);

      // A model turn shown as the user's own puts words in their mouth in
      // their own transcript, and sends them back as something they said.
      expect(
        _failure(await r.getMessagePage('cs1', PageRequest())),
        isA<ServerFailure>(),
      );
    });

    test('renaming a session cannot unpin it', () async {
      final r = repo([FakeApiServer.ok(null)]);

      await r.updateSessionTitle('cs1', 'Renamed');

      expect(server.lastCall.method, 'PATCH');
      expect(server.lastCall.json, {'title': 'Renamed'});
    });

    test('pinning sends only the flag', () async {
      final r = repo([FakeApiServer.ok(null)]);

      await r.updateSessionPinStatus('cs1', true);

      expect(server.lastCall.json, {'isPinned': true});
    });

    test('creating a session returns the one the server made', () async {
      final r = repo([FakeApiServer.ok(session(id: 'new', title: 'New Chat'))]);

      final created = _value(await r.createSession('New Chat'));

      expect(created.id, 'new');
      expect(created.updatedAt.isUtc, isTrue);
    });
  });

  group('a chat turn', () {
    test('the financial context is not sent (audit H12)', () async {
      final r = repo([FakeApiServer.ok({'text': 'Here is what I see.'})]);

      await r.getChatResponse(
        history: const [],
        message: 'How am I doing?',
        transactions: [
          TransactionEntity.manualExpense(
            id: 't1',
            merchant: 'Imtiaz',
            category: 'Grocery',
            amountMinor: 125050,
            dateTime: DateTime.utc(2026, 12, 24),
            paymentMethod: 'Card',
          ),
        ],
        allowedCategories: const ['Grocery'],
      );

      // The server builds the context from the database and caps it. The app
      // used to serialise 30 days of merchants and amounts into every turn,
      // once per model in the fallback chain, with no size limit.
      final body = server.calls.single.json;
      expect(body.keys.toSet(), {'message', 'history'});
      expect(server.calls.single.body.toString(), isNot(contains('Imtiaz')));
    });

    test('a long conversation is trimmed before it is sent', () async {
      final r = repo([FakeApiServer.ok({'text': 'ok'})]);

      await r.getChatResponse(
        history: [
          for (var i = 0; i < 60; i++)
            ChatMessage(
              text: 'turn $i',
              role: i.isEven ? MessageRole.user : MessageRole.model,
              timestamp: DateTime.utc(2026, 12, 24),
            ),
        ],
        message: 'and now?',
        transactions: const [],
        allowedCategories: const [],
      );

      final history = server.calls.single.json['history'] as List;
      expect(history.length, 20);
      // The newest turns, not the oldest: context is what was just said.
      expect((history.last as Map)['text'], 'turn 59');
    });

    test('the reply comes back as a model turn', () async {
      final r = repo([FakeApiServer.ok({'text': 'You spent less this week.'})]);

      final reply = _value(
        await r.getChatResponse(
          history: const [],
          message: 'How am I doing?',
          transactions: const [],
          allowedCategories: const [],
        ),
      );

      expect(reply.role, MessageRole.model);
      expect(reply.text, 'You spent less this week.');
      expect(reply.timestamp.isUtc, isTrue);
    });

    test('no proposal arrives, so the confirmer is never called (audit C2)',
        () async {
      final r = repo([FakeApiServer.ok({'text': 'I would add that for you.'})]);

      var asked = false;
      await r.getChatResponse(
        history: const [],
        message: 'Log 500 on groceries',
        transactions: const [],
        allowedCategories: const ['Grocery'],
        confirmAction: (AiAction action) async {
          asked = true;
          return true;
        },
      );

      // Server-side tool calling is still a backend TODO, so the endpoint
      // answers with text and nothing is proposed. The safety property holds
      // regardless: nothing is written without a proposal, and none comes.
      expect(asked, isFalse);
    });

    test('an answer with no text is a ServerFailure, not an empty bubble',
        () async {
      final r = repo([FakeApiServer.ok({'text': ''})]);

      expect(
        _failure(
          await r.getChatResponse(
            history: const [],
            message: 'hi',
            transactions: const [],
            allowedCategories: const [],
          ),
        ),
        isA<ServerFailure>(),
      );
    });
  });

  group('the one-line AI endpoints', () {
    test('a tip that cannot be fetched reads as a generic tip, not an error',
        () async {
      final r = repo([FakeApiServer.fail(500)]);

      final tip = _value(await r.getDailyFinancialTip());

      // Decoration on a dashboard. An error banner over someone's spending
      // because a tip failed would be the wrong trade.
      expect(tip, isNotEmpty);
    });

    test('a coach note falls back the same way', () async {
      final r = repo([FakeApiServer.fail(503)]);

      expect(_value(await r.getInsightCoachNote(insightSummary: 'x')),
          isNotEmpty);
    });

    test('a purchase plan does not fall back', () async {
      final r = repo([FakeApiServer.fail(500)]);

      // An empty plan would look like advice. The screen shows a retry.
      expect(
        _failure(
          await r.getPurchasePlan(
            purchaseName: 'Laptop',
            amountMinor: 25000000,
            targetDate: DateTime.utc(2027, 6),
            financialSummary: 'summary',
          ),
        ),
        isA<ServerFailure>(),
      );
    });

    test('a purchase plan sends the amount in paise', () async {
      final r = repo([FakeApiServer.ok({'text': 'Cut dining by 20%.'})]);

      await r.getPurchasePlan(
        purchaseName: 'Laptop',
        amountMinor: 25000000,
        targetDate: DateTime.utc(2027, 6),
        financialSummary: 'summary',
      );

      expect(server.lastCall.json['amountMinor'], 25000000);
      expect(server.lastCall.json['targetDate'], '2027-06-01T00:00:00.000Z');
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
