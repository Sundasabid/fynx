import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart';
import '../../config/constants/app_constants.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../services/supabase_functions_client.dart';

class AuthRepositoryImpl implements AuthRepository {
  final firebase_auth.FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthRepositoryImpl({
    firebase_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
  })  : _auth = firebaseAuth ?? firebase_auth.FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  /// Private helper to map Firebase errors to user-friendly messages.
  ///
  /// `user-not-found` deliberately maps to the same generic message as
  /// `wrong-password`/`invalid-credential` — surfacing a distinct "no such
  /// user" message lets an attacker enumerate which emails are registered.
  String _mapFirebaseError(firebase_auth.FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'invalid-email':
        return 'The email address is badly formatted.';
      case 'weak-password':
        return 'The password is too weak.';
      case 'too-many-requests':
        return 'Too many login attempts. Please try again later.';
      default:
        return e.message ?? 'An unknown error occurred.';
    }
  }

  /// Combine FirebaseAuth stream with Firestore user document
  @override
  Stream<UserEntity> get user {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) {
        return UserEntity.empty;
      }
      
      try {
        final doc = await _firestore.collection('users').doc(firebaseUser.uid).get();
        if (doc.exists) {
          final data = doc.data()!;
          final expiresAtTimestamp = data['subscriptionExpiresAt'];
          return UserEntity(
            id: firebaseUser.uid,
            email: firebaseUser.email ?? '',
            displayName: data['fullName'] ?? '',
            monthlyIncome: (data['monthlyIncome'] as num?)?.toDouble() ?? 0.0,
            currency: data['currency'] ?? 'USD',
            onyxPoints: data['onyxPoints'] ?? 0,
            subscriptionTier: data['subscriptionTier'] ?? 'free',
            subscriptionExpiresAt: expiresAtTimestamp is Timestamp
                ? expiresAtTimestamp.toDate()
                : null,
          );
        }
      } catch (e) {
        debugPrint("Error fetching user document: $e");
      }

      // Fallback if Firestore doc is missing or errors out
      return UserEntity(
        id: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        displayName: firebaseUser.displayName ?? '',
      );
    });
  }

  @override
  Future<UserEntity> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      // Note: if createUserWithEmailAndPassword throws 'email-already-in-use',
      // we deliberately do NOT try to sign in with the submitted password to
      // "resume" a possibly-interrupted signup — doing so would mean the
      // signup form performs a real login attempt against an arbitrary
      // existing account using attacker-supplied credentials, i.e. a
      // password-guessing oracle hidden behind "Create Account". A
      // genuinely interrupted signup (Auth account created, Firestore
      // profile never written) should be resumed server-side (e.g. a Cloud
      // Function using the Admin SDK to look up the account by email
      // without needing its password) rather than from the client.
      final userCredential = await _auth
          .createUserWithEmailAndPassword(email: email.trim(), password: password)
          .timeout(AppConstants.networkTimeout);
      final firebaseUser = userCredential.user;

      if (firebaseUser == null) throw Exception("Signup failed: User is null");

      // Set Display Name
      await firebaseUser.updateDisplayName(fullName).timeout(AppConstants.networkTimeout);

      // Create Firestore User Document. merge:true makes this safe to re-run
      // without clobbering anything already written.
      try {
        await _firestore.collection('users').doc(firebaseUser.uid).set({
          'email': email.trim(),
          'fullName': fullName.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          'monthlyIncome': 0.0,
          'currency': 'USD',
          'onyxPoints': 0,
          'subscriptionTier': 'free',
          'requiresEmailVerification': true, // Strict verification for new users
        }, SetOptions(merge: true)).timeout(AppConstants.networkTimeout);
      } on TimeoutException {
        // The Auth account exists but we don't know if the profile write
        // landed. We deliberately don't delete the account or retry the
        // write from here — see the note on the client-side "resume" logic
        // that used to live in this file for why that's handled server-side
        // (a Cloud Function) instead.
        throw Exception(
          "Your account was created, but we couldn't confirm your profile was "
          "saved (connection timed out). Please contact support or try "
          "resetting your password to regain access.",
        );
      }

      // Send Verification Email
      try {
        await firebaseUser.sendEmailVerification().timeout(AppConstants.networkTimeout);
        if (kDebugMode) {
          debugPrint('Verification email sent to $email');
        }
      } catch (e) {
        debugPrint('Failed to send verification email: $e');
        // Delete user if we couldn't send the verification email to prevent orphaned unverified accounts
        await firebaseUser.delete();
        throw Exception("Failed to send verification email. Please try signing up again.");
      }

      // Instantly sign out to force user to verify email first
      await _auth.signOut();

      return UserEntity(
        id: firebaseUser.uid,
        email: email.trim(),
        displayName: fullName.trim(),
      );
    } on firebase_auth.FirebaseAuthException catch (e) {
      throw Exception(_mapFirebaseError(e));
    } on TimeoutException {
      throw Exception(AppConstants.timeoutMessage);
    } catch (e) {
      if (e is Exception) rethrow; // preserve our own clear messages above
      throw Exception("An unexpected error occurred during sign up.");
    }
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth
          .signInWithEmailAndPassword(email: email.trim(), password: password)
          .timeout(AppConstants.networkTimeout);

      final firebaseUser = userCredential.user;
      if (firebaseUser == null) throw Exception("User is null after sign in.");

      // Reload user to get latest emailVerified status
      await firebaseUser.reload().timeout(AppConstants.networkTimeout);
      final updatedUser = _auth.currentUser;
      if (updatedUser == null) throw Exception("User not found after reload.");

      // Check legacy vs new
      bool requiresVerification = false;
      try {
        final doc = await _firestore
            .collection('users')
            .doc(updatedUser.uid)
            .get()
            .timeout(AppConstants.networkTimeout);
        if (doc.exists && doc.data()!.containsKey('requiresEmailVerification')) {
          requiresVerification = doc.data()!['requiresEmailVerification'] == true;
        }
      } catch (e) {
        debugPrint("Error checking verification requirement: $e");
      }

      // Strict Verification Check for users who require it
      if (requiresVerification && !updatedUser.emailVerified) {
        await _auth.signOut();
        throw Exception('unverified_email');
      }
    } on firebase_auth.FirebaseAuthException catch (e) {
      throw Exception(_mapFirebaseError(e));
    } on TimeoutException {
      throw Exception(AppConstants.timeoutMessage);
    } catch (e) {
      if (e.toString().contains('unverified_email')) rethrow;
      throw Exception("An unexpected error occurred during sign in.");
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw Exception("Logout failed.");
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Deliberately swallow "account doesn't exist" style errors — the UI
      // must show the same "check your inbox" outcome whether or not the
      // email is registered, otherwise this becomes an enumeration oracle.
      if (e.code == 'user-not-found' || e.code == 'invalid-email') {
        _revokeSessionsForPasswordResetBestEffort(email);
        return;
      }
      throw Exception("Failed to send reset email.");
    } catch (e) {
      throw Exception("Failed to send reset email.");
    }

    // Firebase's own reset page (outside this app) doesn't revoke the
    // user's existing sessions when the reset completes, so a stolen
    // session would otherwise survive a password reset indefinitely.
    // Revoking now, at request time, closes that — see
    // functions/index.js:revokeSessionsForPasswordReset for the trade-off.
    _revokeSessionsForPasswordResetBestEffort(email);
  }

  void _revokeSessionsForPasswordResetBestEffort(String email) {
    // Fire-and-forget: this is a defense-in-depth side effect, not the
    // primary reset flow — a network hiccup here must never surface as a
    // "reset failed" error to the user.
    unawaited(() async {
      try {
        await SupabaseFunctionsClient.invoke(
          'revoke-sessions-password-reset',
          requireAuth: false,
          body: {'email': email.trim()},
        );
      } catch (_) {
        // Best-effort only — swallow.
      }
    }());
  }

  @override
  Future<void> resendVerificationEmail({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = userCredential.user;
      if (user != null && !user.emailVerified) {
        await user.sendEmailVerification();
      }
      await _auth.signOut();
    } on firebase_auth.FirebaseAuthException catch (e) {
      throw Exception(_mapFirebaseError(e));
    } catch (e) {
      throw Exception("Failed to resend verification email.");
    }
  }

  @override
  Future<void> updateFinancialProfile({
    double? monthlyIncome,
    String? currency,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not authenticated.");

    final updates = <String, dynamic>{};
    if (monthlyIncome != null) updates['monthlyIncome'] = monthlyIncome;
    if (currency != null) updates['currency'] = currency;

    if (updates.isNotEmpty) {
      await _firestore.collection('users').doc(user.uid).update(updates);
    }
  }

  @override
  Future<void> awardOnyxPoints({
    required String reason,
    required String challengeId,
  }) async {
    if (_auth.currentUser == null) throw Exception("User not authenticated.");

    await SupabaseFunctionsClient.invoke(
      'award-onyx-points',
      body: {'reason': reason, 'challengeId': challengeId},
    );
  }

  @override
  Future<void> revokeAllSessions() async {
    if (_auth.currentUser == null) throw Exception("User not authenticated.");
    await SupabaseFunctionsClient.invoke('revoke-sessions');
  }

  @override
  Future<void> updateEmail({
    required String newEmail,
    required String password,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not authenticated.");

    try {
      // Re-authenticate before sensitive operation
      final cred = firebase_auth.EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
      await user.reauthenticateWithCredential(cred);
      
      await user.verifyBeforeUpdateEmail(newEmail.trim());
      
      // Also update in Firestore
      await _firestore.collection('users').doc(user.uid).update({
        'email': newEmail.trim(),
      });
    } on firebase_auth.FirebaseAuthException catch (e) {
      throw Exception(_mapFirebaseError(e));
    } catch (e) {
      throw Exception("Failed to update email.");
    }
  }
}
