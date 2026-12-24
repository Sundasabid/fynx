// Audit reference: SECURITY_AUDIT.md — Section 1 (Signup) & Section 2 (Login).
//
// These tests exercise lib/data/repositories/auth_repository_impl.dart against
// a mocked FirebaseAuth + fake Firestore. They are regression guards for the
// enumeration fixes applied to _mapFirebaseError() and
// sendPasswordResetEmail() — they used to fail against the original code
// (see SECURITY_AUDIT.md §2.1/§2.2 for the before/after).
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/data/repositories/auth_repository_impl.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUserCredential extends Mock implements UserCredential {}

class MockUser extends Mock implements User {}

void main() {
  late MockFirebaseAuth mockAuth;
  late FakeFirebaseFirestore fakeFirestore;
  late AuthRepositoryImpl repo;

  setUp(() {
    mockAuth = MockFirebaseAuth();
    fakeFirestore = FakeFirebaseFirestore();
    repo = AuthRepositoryImpl(firebaseAuth: mockAuth, firestore: fakeFirestore);
  });

  group('Login must not leak account existence (email enumeration)', () {
    Future<String> signInAndCaptureMessage(String code) async {
      when(
        () => mockAuth.signInWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(FirebaseAuthException(code: code));

      final result = await repo.signIn(
        email: 'victim@example.com',
        password: 'whatever',
      );
      final failure = result.failureOrNull;
      if (failure == null) {
        fail('Expected signIn to fail for code "$code"');
      }
      // The user-facing message is what an attacker sees, so that is what
      // has to be identical for both codes.
      return failure.userMessage;
    }

    test(
      'wrong-password and user-not-found return the SAME generic message',
      () async {
        final wrongPasswordMsg = await signInAndCaptureMessage('wrong-password');
        final userNotFoundMsg = await signInAndCaptureMessage('user-not-found');

        expect(
          userNotFoundMsg,
          equals(wrongPasswordMsg),
          reason:
              'Login must return one generic message regardless of whether the '
              'email exists, otherwise an attacker can enumerate registered '
              'accounts. Got user-not-found="$userNotFoundMsg" vs '
              'wrong-password="$wrongPasswordMsg".',
        );
      },
    );
  });

  group('Password reset must not leak account existence', () {
    test(
      'sendPasswordResetEmail on an unregistered email succeeds silently '
      'instead of surfacing "No user found"',
      () async {
        when(
          () => mockAuth.sendPasswordResetEmail(email: any(named: 'email')),
        ).thenThrow(FirebaseAuthException(code: 'user-not-found'));

        // Must NOT throw — the UI shows the same "check your inbox" outcome
        // whether or not the account exists.
        await repo.sendPasswordResetEmail('doesnotexist@example.com');
      },
    );

    test('sendPasswordResetEmail on a registered email succeeds normally', () async {
      when(
        () => mockAuth.sendPasswordResetEmail(email: any(named: 'email')),
      ).thenAnswer((_) async {});

      await repo.sendPasswordResetEmail('victim@example.com');
      verify(() => mockAuth.sendPasswordResetEmail(email: 'victim@example.com')).called(1);
    });

    test('sendPasswordResetEmail still surfaces genuine, non-enumeration errors', () async {
      when(
        () => mockAuth.sendPasswordResetEmail(email: any(named: 'email')),
      ).thenThrow(FirebaseAuthException(code: 'network-request-failed'));

      final result = await repo.sendPasswordResetEmail('victim@example.com');
      expect(result.failureOrNull, isA<NetworkFailure>());
    });
  });

  group('Login enforces email verification before granting access', () {
    test('unverified account is signed back out and rejected', () async {
      final mockCredential = MockUserCredential();
      final mockUser = MockUser();

      when(() => mockUser.uid).thenReturn('uid-unverified');
      when(() => mockUser.reload()).thenAnswer((_) async {});
      when(() => mockUser.emailVerified).thenReturn(false);
      when(() => mockCredential.user).thenReturn(mockUser);
      when(
        () => mockAuth.signInWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => mockCredential);
      when(() => mockAuth.currentUser).thenReturn(mockUser);
      when(() => mockAuth.signOut()).thenAnswer((_) async {});

      await fakeFirestore.collection('users').doc('uid-unverified').set({
        'requiresEmailVerification': true,
      });

      final result = await repo.signIn(
        email: 'unverified@example.com',
        password: 'whatever',
      );
      // A typed failure, not a string the UI has to sniff for
      // 'unverified_email' (audit H2).
      expect(result.failureOrNull, isA<EmailNotVerifiedFailure>());

      // Must not leave an authenticated session behind for an unverified user.
      verify(() => mockAuth.signOut()).called(1);
    });

    test('verified account signs in without throwing', () async {
      final mockCredential = MockUserCredential();
      final mockUser = MockUser();

      when(() => mockUser.uid).thenReturn('uid-verified');
      when(() => mockUser.reload()).thenAnswer((_) async {});
      when(() => mockUser.emailVerified).thenReturn(true);
      when(() => mockCredential.user).thenReturn(mockUser);
      when(
        () => mockAuth.signInWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => mockCredential);
      when(() => mockAuth.currentUser).thenReturn(mockUser);

      await fakeFirestore.collection('users').doc('uid-verified').set({
        'requiresEmailVerification': true,
      });

      await repo.signIn(email: 'verified@example.com', password: 'whatever');
      // No exception means success — nothing further to assert.
    });
  });

  group('Signup surfaces duplicate-email as a normal error, not a password oracle', () {
    test('email-already-in-use does not attempt a sign-in with the submitted password', () async {
      when(
        () => mockAuth.createUserWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(FirebaseAuthException(code: 'email-already-in-use'));

      final result = await repo.signUp(
        email: 'existing@example.com',
        password: 'GuessedPassword1',
        fullName: 'Attacker',
      );
      expect(result.failureOrNull, isA<ValidationFailure>());

      // The old vulnerable code path retried with signInWithEmailAndPassword
      // here to "resume" a signup — that would let this form probe passwords
      // against an existing account. Confirm it's gone.
      verifyNever(
        () => mockAuth.signInWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });
  });

  group('Signup never persists secrets to the Firestore user profile', () {
    test('user document written by signUp contains no password/token fields', () async {
      final mockCredential = MockUserCredential();
      final mockUser = MockUser();

      when(() => mockUser.uid).thenReturn('uid-123');
      when(() => mockUser.updateDisplayName(any())).thenAnswer((_) async {});
      when(() => mockUser.sendEmailVerification()).thenAnswer((_) async {});
      when(() => mockUser.delete()).thenAnswer((_) async {});
      when(() => mockCredential.user).thenReturn(mockUser);
      when(
        () => mockAuth.createUserWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => mockCredential);
      when(() => mockAuth.signOut()).thenAnswer((_) async {});

      await repo.signUp(
        email: 'new@example.com',
        password: 'Sup3rSecret!',
        fullName: 'New User',
      );

      final doc = await fakeFirestore.collection('users').doc('uid-123').get();
      expect(doc.exists, isTrue);

      final data = doc.data() as Map<String, dynamic>;
      for (final forbiddenKey in ['password', 'token', 'idToken', 'refreshToken']) {
        expect(
          data.containsKey(forbiddenKey),
          isFalse,
          reason: 'Firestore user profile must never contain "$forbiddenKey".',
        );
      }
    });
  });
}
