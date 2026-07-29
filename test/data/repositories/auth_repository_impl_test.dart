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

      try {
        await repo.signIn(email: 'victim@example.com', password: 'whatever');
        fail('Expected signIn to throw for code "$code"');
      } catch (e) {
        return e.toString();
      }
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

      expect(
        () => repo.sendPasswordResetEmail('victim@example.com'),
        throwsA(isA<Exception>()),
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
