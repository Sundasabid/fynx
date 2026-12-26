import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/data/repositories/api_debt_repository.dart';
import 'package:penny/data/repositories/api_subscription_repository.dart';
import 'package:penny/data/repositories/api_vault_repository.dart';
import 'package:penny/domain/entities/debt.dart';
import 'package:penny/domain/entities/subscription.dart';

import 'fake_api_server.dart';

/// Vaults, debts and subscriptions share one data source, so these cover the
/// shape once and then each collection's own wire format.
void main() {
  late FakeApiServer server;

  FakeApiServer serving(List<ApiReply> replies) =>
      server = FakeApiServer.replying(replies);

  group('the shape all three share', () {
    test('the list read is capped, never open', () async {
      final repo = ApiVaultRepository(serving([FakeApiServer.ok([])]).client);

      await repo.getVaults();

      expect(server.lastCall.method, 'GET');
      expect(server.lastCall.path, '/vaults');
      expect(server.lastCall.query['limit'], 200);
    });

    test('creating posts to the collection with the app\'s own id', () async {
      final repo = ApiDebtRepository(serving([FakeApiServer.ok(null)]).client);

      await repo.addDebt(
        DebtEntity(
          id: 'client-uuid',
          personName: 'Ali',
          amountMinor: 500000,
          dateTime: DateTime.utc(2026, 12, 24),
          type: DebtType.lended,
        ),
      );

      expect(server.lastCall.method, 'POST');
      expect(server.lastCall.path, '/debts');
      expect(server.lastCall.json['id'], 'client-uuid');
    });

    test('editing patches the one record by id', () async {
      final repo = ApiSubscriptionRepository(
        serving([FakeApiServer.ok(null)]).client,
      );

      await repo.updateSubscription(
        SubscriptionEntity(
          id: 'sub-1',
          name: 'Netflix',
          amountMinor: 110000,
          nextDueDate: DateTime.utc(2027),
          cycle: BillingCycle.monthly,
          category: 'Entertainment',
        ),
      );

      expect(server.lastCall.method, 'PATCH');
      expect(server.lastCall.path, '/subscriptions/sub-1');
    });

    test('deleting addresses the record by id', () async {
      final repo = ApiVaultRepository(serving([FakeApiServer.ok(null)]).client);

      await repo.deleteVault('v1');

      expect(server.lastCall.method, 'DELETE');
      expect(server.lastCall.path, '/vaults/v1');
    });

    test('a failure is a Failure, for every one of them', () async {
      final vaults = ApiVaultRepository(
        serving([FakeApiServer.fail(500)]).client,
      );
      expect(_failure(await vaults.getVaults()), isA<ServerFailure>());

      final debts = ApiDebtRepository(
        serving([FakeApiServer.fail(404)]).client,
      );
      expect(_failure(await debts.deleteDebt('x')), isA<NotFoundFailure>());

      final subs = ApiSubscriptionRepository(
        serving([FakeApiServer.fail(401)]).client,
      );
      expect(
        _failure(await subs.getSubscriptions()),
        isA<UnauthorizedFailure>(),
      );
    });
  });

  group('vaults', () {
    test('both amounts arrive as paise', () async {
      final repo = ApiVaultRepository(
        serving([
          FakeApiServer.ok([
            {
              'id': 'v1',
              'name': 'Hajj',
              'targetAmountMinor': 50000000,
              'savedAmountMinor': 12500050,
              'colorHex': '0xFF4CAF50',
              'iconName': 'mosque',
              'createdAt': '2026-12-24T09:30:00.000Z',
            },
          ]),
        ]).client,
      );

      final vault = _value(await repo.getVaults()).single;

      expect(vault.targetAmountMinor, 50000000);
      expect(vault.savedAmountMinor, 12500050);
      expect(vault.createdAt.isUtc, isTrue);
    });
  });

  group('debts', () {
    test('lended and borrowed are not interchangeable', () async {
      final repo = ApiDebtRepository(
        serving([
          FakeApiServer.ok([
            {
              'id': 'd1',
              'personName': 'Ali',
              'phoneNumber': null,
              'amountMinor': 500000,
              'dateTime': '2026-12-24T09:30:00.000Z',
              'type': 'borrowed',
              'isSettled': false,
            },
          ]),
        ]).client,
      );

      final debt = _value(await repo.getDebts()).single;

      // Reading one as the other reverses who owes whom, which is the single
      // fact the screen exists to record.
      expect(debt.type, DebtType.borrowed);
      expect(debt.isSettled, isFalse);
    });

    test('a type the app does not know fails the read', () async {
      final repo = ApiDebtRepository(
        serving([
          FakeApiServer.ok([
            {
              'id': 'd1',
              'personName': 'Ali',
              'amountMinor': 1,
              'dateTime': '2026-12-24T09:30:00.000Z',
              'type': 'gifted',
            },
          ]),
        ]).client,
      );

      expect(_failure(await repo.getDebts()), isA<ServerFailure>());
    });

    test(
      'settling sends the whole record, so the flag cannot be lost',
      () async {
        final repo = ApiDebtRepository(
          serving([FakeApiServer.ok(null)]).client,
        );

        await repo.updateDebt(
          DebtEntity(
            id: 'd1',
            personName: 'Ali',
            amountMinor: 500000,
            dateTime: DateTime.utc(2026, 12, 24),
            type: DebtType.lended,
            isSettled: true,
          ),
        );

        expect(server.lastCall.json['isSettled'], isTrue);
        expect(server.lastCall.json['type'], 'lended');
      },
    );
  });

  group('subscriptions', () {
    test(
      'the billing cycle is the one on the bill, not normalised here',
      () async {
        final repo = ApiSubscriptionRepository(
          serving([
            FakeApiServer.ok([
              {
                'id': 's1',
                'name': 'Domain',
                'amountMinor': 1200000,
                'nextDueDate': '2027-03-01T00:00:00.000Z',
                'cycle': 'yearly',
                'category': 'Tools',
              },
            ]),
          ]).client,
        );

        final sub = _value(await repo.getSubscriptions()).single;

        // Storing a monthly twelfth would bake a rounding error into the
        // record; the radar screen divides where it needs to.
        expect(sub.cycle, BillingCycle.yearly);
        expect(sub.amountMinor, 1200000);
      },
    );

    test('a cycle the app does not know fails the read', () async {
      final repo = ApiSubscriptionRepository(
        serving([
          FakeApiServer.ok([
            {
              'id': 's1',
              'name': 'Odd',
              'amountMinor': 1,
              'nextDueDate': '2027-03-01T00:00:00.000Z',
              'cycle': 'fortnightly',
              'category': 'Tools',
            },
          ]),
        ]).client,
      );

      // Reading a yearly bill as monthly would overstate what someone spends
      // by twelve times, on the screen whose whole job is that figure.
      expect(_failure(await repo.getSubscriptions()), isA<ServerFailure>());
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
