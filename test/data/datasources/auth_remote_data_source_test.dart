import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/network/token_store.dart';
import 'package:penny/data/datasources/auth_remote_data_source.dart';
import 'package:penny/data/repositories/api_auth_repository.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/domain/repositories/auth_repository.dart';

import 'fake_api_server.dart';

/// Storage that lives in a map, so the test needs no platform channel.
class _MemoryStore implements SecureKeyValueStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  late FakeApiServer server;
  late _MemoryStore storage;
  late TokenStore tokens;
  late AuthRemoteDataSource remote;
  late AuthRepository repository;

  /// How many times the data source said the session had ended. `di.dart`
  /// hangs the clearing of cached personal data off this.
  late int signedOutCalls;

  void serve(ApiReply Function(RequestOptions options) reply) {
    server = FakeApiServer(reply);
    storage = _MemoryStore();
    tokens = TokenStore(storage: storage);
    signedOutCalls = 0;
    remote = AuthRemoteDataSource(
      client: server.client,
      tokens: tokens,
      onSignedOut: () => signedOutCalls += 1,
    );
    repository = ApiAuthRepository(remote);
  }

  tearDown(() async => remote.dispose());

  Map<String, Object?> profile({
    String id = 'u1',
    String email = 'someone@example.com',
    String? fullName = 'Someone',
    int? monthlyIncomeMinor,
    int onyxPoints = 0,
    Map<String, Object?>? preferences,
  }) => {
    'id': id,
    'email': email,
    'fullName': fullName,
    'phoneNumber': null,
    'photoUrl': null,
    'bio': null,
    'monthlyIncomeMinor': monthlyIncomeMinor,
    'currency': 'PKR',
    'onyxPoints': onyxPoints,
    'preferences':
        preferences ??
        {
          'autoScanReceipts': true,
          'pushNotifications': true,
          'emailReports': false,
        },
  };

  /// A server that logs in, then answers /me.
  void serveSignIn({Map<String, Object?>? me}) {
    serve((options) {
      if (options.path == '/auth/login') {
        return FakeApiServer.ok({
          'accessToken': 'access-1',
          'refreshToken': 'refresh-1',
        });
      }
      return FakeApiServer.ok(me ?? profile());
    });
  }

  group('signing in', () {
    test('stores the pair in secure storage and nowhere else', () async {
      serveSignIn();

      await repository.signIn(email: 'someone@example.com', password: 'pw');

      // Keychain / Keystore only (CLAUDE.md never-ignore rule 8).
      expect(storage.values['fynx.auth.access_token'], 'access-1');
      expect(storage.values['fynx.auth.refresh_token'], 'refresh-1');
      expect(tokens.hasSession, isTrue);
    });

    test('fetches the profile and pushes it to the user stream', () async {
      serveSignIn(me: profile(fullName: 'Hadeeq', monthlyIncomeMinor: 5000000));

      final seen = <UserEntity>[];
      final sub = repository.user.listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      await repository.signIn(email: 'someone@example.com', password: 'pw');
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(seen.first, UserEntity.empty);
      expect(seen.last.fullName, 'Hadeeq');
      // Paise, read straight through as an integer.
      expect(seen.last.monthlyIncomeMinor, 5000000);
      expect(seen.last.preferences.emailReports, isFalse);
    });

    test('the email is trimmed before it is sent', () async {
      serveSignIn();

      await repository.signIn(email: '  someone@example.com  ', password: 'pw');

      expect(server.calls.first.json['email'], 'someone@example.com');
    });

    test(
      'an unverified account is its own failure, not a wrong password',
      () async {
        serve(
          (_) => (
            status: 403,
            body: {
              'success': false,
              'message': 'Verify your email first',
              'code': 'email_not_verified',
              'data': {'email': 'someone@example.com'},
            },
          ),
        );

        final result = await repository.signIn(
          email: 'someone@example.com',
          password: 'pw',
        );

        // The login screen keys its "resend verification" state off this.
        final failure = _failure(result);
        expect(failure, isA<EmailNotVerifiedFailure>());
        expect(
          (failure as EmailNotVerifiedFailure).email,
          'someone@example.com',
        );
        expect(tokens.hasSession, isFalse);
      },
    );

    test('a wrong password stores nothing', () async {
      serve((_) => FakeApiServer.fail(401, message: 'bad credentials'));

      final result = await repository.signIn(
        email: 'someone@example.com',
        password: 'wrong',
      );

      expect(_failure(result), isA<UnauthorizedFailure>());
      expect(storage.values, isEmpty);
      expect(tokens.hasSession, isFalse);
    });
  });

  group('signing up', () {
    test('sends a client-generated id and never claims a session', () async {
      serve((_) => FakeApiServer.ok(null));

      final result = await repository.signUp(
        email: '  new@example.com ',
        password: 'pw',
        fullName: '  New Person  ',
      );

      final body = server.calls.single.json;
      expect(body['id'], isNotEmpty);
      expect(body['email'], 'new@example.com');
      expect(body['fullName'], 'New Person');

      // No tokens: the address has to be verified before a sign-in succeeds.
      expect(storage.values, isEmpty);
      expect(_value(result).email, 'new@example.com');
    });

    test('a duplicate address is a conflict the form can read', () async {
      serve((_) => FakeApiServer.fail(409));

      final result = await repository.signUp(
        email: 'taken@example.com',
        password: 'pw',
        fullName: 'Someone',
      );

      expect(_failure(result), isA<ConflictFailure>());
    });
  });

  group('signing out', () {
    test('revokes this device\'s token and clears the keystore', () async {
      serveSignIn();
      await repository.signIn(email: 'someone@example.com', password: 'pw');

      await repository.signOut();

      final logout = server.calls.firstWhere((c) => c.path == '/auth/logout');
      expect(logout.json['refreshToken'], 'refresh-1');
      expect(storage.values, isEmpty);
      expect(tokens.accessToken, isNull);
    });

    test('a failed logout still signs the person out of this phone', () async {
      var loggedIn = false;
      serve((options) {
        if (options.path == '/auth/login') {
          loggedIn = true;
          return FakeApiServer.ok({
            'accessToken': 'access-1',
            'refreshToken': 'refresh-1',
          });
        }
        if (options.path == '/auth/logout') return FakeApiServer.fail(500);
        return FakeApiServer.ok(profile());
      });

      await repository.signIn(email: 'someone@example.com', password: 'pw');
      expect(loggedIn, isTrue);

      final result = await repository.signOut();

      // Leaving a live session on a shared device because the network
      // dropped is the worse outcome by a distance.
      expect(result, isA<Ok<void>>());
      expect(storage.values, isEmpty);
    });

    test('the stream reports signed out', () async {
      serveSignIn();
      await repository.signIn(email: 'someone@example.com', password: 'pw');

      final seen = <UserEntity>[];
      final sub = repository.user.listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      await repository.signOut();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      // Not silence: the router switches on empty, and a stream that just
      // went quiet would leave it on the signed-in screen.
      expect(seen.last, UserEntity.empty);
    });

    test('revoke-all clears this device too', () async {
      serveSignIn();
      await repository.signIn(email: 'someone@example.com', password: 'pw');

      await repository.revokeAllSessions();

      expect(storage.values, isEmpty);
      expect(tokens.hasSession, isFalse);
    });

    test('says the session ended, whichever way it ended', () async {
      serveSignIn();
      await repository.signIn(email: 'someone@example.com', password: 'pw');
      expect(signedOutCalls, 0);

      await repository.signOut();

      // One hook, so cached personal data — receipt photos, among others —
      // goes with the account (CLAUDE.md §4).
      expect(signedOutCalls, 1);
    });

    test('and says it for revoke-all too', () async {
      serveSignIn();
      await repository.signIn(email: 'someone@example.com', password: 'pw');

      await repository.revokeAllSessions();

      expect(signedOutCalls, 1);
    });

    test('and for a refresh the server refused', () async {
      serveSignIn();
      await repository.signIn(email: 'someone@example.com', password: 'pw');

      // What the auth interceptor calls when a refresh comes back refused.
      remote.markSignedOut();

      expect(signedOutCalls, 1);
    });

    test('once, not on every later push of the same nothing', () async {
      serveSignIn();
      await repository.signIn(email: 'someone@example.com', password: 'pw');

      await repository.signOut();
      remote.markSignedOut();
      remote.markSignedOut();

      // Only the way out fires it. A signed-out session pushed again is not
      // a second sign-out.
      expect(signedOutCalls, 1);
    });

    test('not for the null pushed at launch with no stored session', () async {
      serve((_) => FakeApiServer.ok(profile()));

      await remote.restoreSession();

      // Nothing to clear, and nobody signed out: an app opened fresh would
      // otherwise run the logout work on every cold start.
      expect(signedOutCalls, 0);
    });
  });

  group('restoring a session', () {
    test('a stored token signs the app back in at launch', () async {
      serveSignIn();
      storage.values['fynx.auth.access_token'] = 'access-1';
      storage.values['fynx.auth.refresh_token'] = 'refresh-1';

      final first = await repository.user.first;

      expect(first.email, 'someone@example.com');
    });

    test('no stored token means signed out, with no request made', () async {
      serveSignIn();

      final first = await repository.user.first;

      expect(first, UserEntity.empty);
      expect(server.calls, isEmpty);
    });

    test('a dead connection at launch does not clear the session', () async {
      serve((_) => throw StateError('unreachable'));
      storage.values['fynx.auth.access_token'] = 'access-1';
      storage.values['fynx.auth.refresh_token'] = 'refresh-1';

      await repository.user.first;

      // A tunnel is not a sign-out. The interceptor clears the tokens when
      // the server actually refuses them, and only then.
      expect(storage.values['fynx.auth.refresh_token'], 'refresh-1');
    });
  });

  group('profile updates', () {
    test('only the changed fields are sent', () async {
      serve((_) => FakeApiServer.ok(profile(fullName: 'Renamed')));

      await repository.updateProfile(fullName: '  Renamed  ');

      final call = server.calls.single;
      expect(call.method, 'PATCH');
      expect(call.path, '/me');
      // Sending the whole profile would let a stale screen overwrite a field
      // someone changed elsewhere.
      expect(call.json, {'fullName': 'Renamed'});
    });

    test('the name is written as fullName, never displayName', () async {
      serve((_) => FakeApiServer.ok(profile(fullName: 'Renamed')));

      await repository.updateProfile(fullName: 'Renamed');

      // The profile screen used to write one key while the read looked for
      // the other, so a saved name never came back (audit H3).
      expect(server.calls.single.json.containsKey('displayName'), isFalse);
      expect(server.calls.single.json['fullName'], 'Renamed');
    });

    test('an update pushes the new profile without a second request', () async {
      serve((_) => FakeApiServer.ok(profile(fullName: 'Renamed')));

      final seen = <String?>[];
      final sub = repository.user.listen((u) => seen.add(u.fullName));
      await Future<void>.delayed(Duration.zero);

      await repository.updateProfile(fullName: 'Renamed');
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(seen.last, 'Renamed');
      // The PATCH returns the profile, so following it with a GET would be
      // a round trip for data already in hand.
      expect(server.calls.length, 1);
    });

    test(
      'a Save on an untouched form costs nothing and reports no error',
      () async {
        serve((_) => FakeApiServer.ok(profile()));

        final result = await repository.updateProfile();

        expect(result, isA<Ok<void>>());
        expect(server.calls, isEmpty);
      },
    );

    test('the financial profile sends paise', () async {
      serve((_) => FakeApiServer.ok(profile(monthlyIncomeMinor: 15000000)));

      await repository.updateFinancialProfile(
        monthlyIncomeMinor: 15000000,
        currency: 'PKR',
      );

      expect(server.calls.single.path, '/me/financial-profile');
      expect(server.calls.single.json, {
        'monthlyIncomeMinor': 15000000,
        'currency': 'PKR',
      });
    });

    test('preferences reach the settings screen through auth state', () async {
      serve(
        (_) => FakeApiServer.ok(
          profile(
            preferences: {
              'autoScanReceipts': false,
              'pushNotifications': true,
              'emailReports': true,
            },
          ),
        ),
      );

      final seen = <UserPreferences>[];
      final sub = repository.user.listen((u) => seen.add(u.preferences));
      await Future<void>.delayed(Duration.zero);

      await repository.updatePreferences(autoScanReceipts: false);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      // Read from auth state, so the settings screen does not fetch the
      // profile for itself (audit H11).
      expect(seen.last.autoScanReceipts, isFalse);
      expect(seen.last.emailReports, isTrue);
      expect(server.calls.single.json, {'autoScanReceipts': false});
    });
  });

  group('onyx points', () {
    test('the client sends a reason, never an amount (audit H9)', () async {
      serve((_) => FakeApiServer.ok(profile(onyxPoints: 50)));

      await repository.awardOnyxPoints(
        reason: 'challenge_completed',
        challengeId: 'ch1',
      );

      final body = server.calls.single.json;
      expect(server.calls.single.path, '/me/onyx-points');
      expect(body, {'reason': 'challenge_completed', 'challengeId': 'ch1'});
      // The server decides the value and makes the challenge's state change
      // in the same transaction. A client that could name a figure could
      // grant itself any figure.
      expect(body.containsKey('points'), isFalse);
      expect(body.containsKey('amount'), isFalse);
    });

    test('the new total arrives through the user stream', () async {
      serve((_) => FakeApiServer.ok(profile(onyxPoints: 50)));

      final seen = <int>[];
      final sub = repository.user.listen((u) => seen.add(u.onyxPoints));
      await Future<void>.delayed(Duration.zero);

      await repository.awardOnyxPoints(
        reason: 'challenge_completed',
        challengeId: 'ch1',
      );
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(seen.last, 50);
    });

    test('a rejected award leaves the total alone', () async {
      serve((_) => FakeApiServer.fail(403, message: 'already completed'));

      final result = await repository.awardOnyxPoints(
        reason: 'challenge_completed',
        challengeId: 'ch1',
      );

      expect(_failure(result), isA<UnauthorizedFailure>());
    });
  });

  group('account recovery', () {
    test(
      'a password reset succeeds for any address, so none can be probed',
      () async {
        serve((_) => FakeApiServer.ok(null));

        final result = await repository.sendPasswordResetEmail(
          ' nobody@example.com ',
        );

        expect(result, isA<Ok<void>>());
        expect(server.calls.single.json, {'email': 'nobody@example.com'});
      },
    );

    test('changing the address needs the current password', () async {
      serve((_) => FakeApiServer.ok(null));

      await repository.updateEmail(
        newEmail: 'new@example.com',
        password: 'current-pw',
      );

      final call = server.calls.single;
      expect(call.method, 'PATCH');
      expect(call.path, '/me/email');
      expect(call.json['newEmail'], 'new@example.com');
      expect(call.json['password'], 'current-pw');
    });

    test('resending verification goes to the public route', () async {
      serve((_) => FakeApiServer.ok(null));

      await repository.resendVerificationEmail(
        email: 'someone@example.com',
        password: 'pw',
      );

      expect(server.calls.single.path, '/auth/resend-verification');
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
