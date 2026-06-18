import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final firebase_auth.FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthRepositoryImpl({
    firebase_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
  })  : _auth = firebaseAuth ?? firebase_auth.FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  /// Private helper to map Firebase errors to user-friendly messages
  String _mapFirebaseError(firebase_auth.FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No user found with this email.';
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
          return UserEntity(
            id: firebaseUser.uid,
            email: firebaseUser.email ?? '',
            displayName: data['fullName'] ?? '',
            monthlyIncome: (data['monthlyIncome'] ?? 0).toDouble(),
            currency: data['currency'] ?? 'USD',
            onyxPoints: data['onyxPoints'] ?? 0,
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
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final firebaseUser = userCredential.user;
      if (firebaseUser == null) throw Exception("Signup failed: User is null");

      // Set Display Name
      await firebaseUser.updateDisplayName(fullName);

      // Create Firestore User Document
      await _firestore.collection('users').doc(firebaseUser.uid).set({
        'email': email.trim(),
        'fullName': fullName.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'monthlyIncome': 0.0,
        'currency': 'USD',
        'onyxPoints': 0,
        'requiresEmailVerification': true, // Strict verification for new users
      });

      // Send Verification Email
      try {
        await firebaseUser.sendEmailVerification();
        debugPrint('📧 Verification email sent to $email');
      } catch (e) {
        debugPrint('📧 Failed to send verification email: $e');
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
    } catch (e) {
      throw Exception("An unexpected error occurred during sign up.");
    }
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final firebaseUser = userCredential.user;
      if (firebaseUser == null) throw Exception("User is null after sign in.");
      
      // Reload user to get latest emailVerified status
      await firebaseUser.reload();
      final updatedUser = _auth.currentUser;
      if (updatedUser == null) throw Exception("User not found after reload.");
      
      // Check legacy vs new
      bool requiresVerification = false;
      try {
        final doc = await _firestore.collection('users').doc(updatedUser.uid).get();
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
      throw Exception(_mapFirebaseError(e));
    } catch (e) {
      throw Exception("Failed to send reset email.");
    }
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
  Future<void> updateOnyxPoints(int amount) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not authenticated.");

    await _firestore.collection('users').doc(user.uid).update({
      'onyxPoints': FieldValue.increment(amount),
    });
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
