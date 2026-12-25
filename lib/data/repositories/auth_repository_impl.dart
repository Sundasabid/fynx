import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

import '../../config/constants/app_constants.dart';
import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/utils/app_logger.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../services/supabase_functions_client.dart';
import '../../core/money/money.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    firebase_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
  }) : _auth = firebaseAuth ?? firebase_auth.FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final firebase_auth.FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  firebase_auth.User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) throw const UnauthorizedFailure();
    return user;
  }

  /// Auth state combined with the Firestore profile document.
  @override
  Stream<UserEntity> get user {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return UserEntity.empty;

      try {
        final doc = await _userDoc(firebaseUser.uid).get();
        final data = doc.data();
        if (doc.exists && data != null) {
          final prefs = data['preferences'] as Map<String, dynamic>?;
          return UserEntity(
            id: firebaseUser.uid,
            email: firebaseUser.email ?? '',
            fullName: data['fullName'] ?? '',
            phoneNumber: data['phoneNumber'] as String?,
            bio: data['bio'] as String?,
            monthlyIncomeMinor: data['monthlyIncomeMinor'] != null
          ? Money.fromJson(data['monthlyIncomeMinor'])
          : Money.fromLegacyMajor(data['monthlyIncome']),
            currency: data['currency'] ?? 'USD',
            onyxPoints: data['onyxPoints'] ?? 0,
            // Read here so the settings screen does not fetch the user
            // document for itself (audit H11).
            preferences: UserPreferences(
              autoScanReceipts: prefs?['autoScanReceipts'] as bool? ?? true,
              pushNotifications: prefs?['pushNotifications'] as bool? ?? true,
              emailReports: prefs?['emailReports'] as bool? ?? false,
            ),
          );
        }
      } catch (error) {
        AppLogger.error('auth', 'profile fetch failed', error);
      }

      // The auth account exists but the profile document does not.
      return UserEntity(
        id: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        fullName: firebaseUser.displayName ?? '',
      );
    });
  }

  @override
  Future<Result<UserEntity>> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      // If createUserWithEmailAndPassword throws 'email-already-in-use' we
      // deliberately do NOT try to sign in with the submitted password to
      // "resume" a possibly-interrupted signup: that would make the signup
      // form perform a real login attempt against an arbitrary existing
      // account with attacker-supplied credentials — a password-guessing
      // oracle behind "Create Account". A genuinely interrupted signup is
      // resumed server-side with the Admin SDK, not from the client.
      final credential = await _auth
          .createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
          .timeout(AppConstants.networkTimeout);

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        return const Err(UnknownFailure(debugDetail: 'signUp: user was null'));
      }

      await firebaseUser
          .updateDisplayName(fullName)
          .timeout(AppConstants.networkTimeout);

      // merge:true makes the profile write safe to re-run.
      try {
        await _userDoc(firebaseUser.uid)
            .set({
              'email': email.trim(),
              'fullName': fullName.trim(),
              'createdAt': FieldValue.serverTimestamp(),
              'monthlyIncome': 0.0,
              'currency': 'USD',
              'onyxPoints': 0,
              'requiresEmailVerification': true,
            }, SetOptions(merge: true))
            .timeout(AppConstants.networkTimeout);
      } on TimeoutException {
        // The auth account exists but we cannot tell whether the profile
        // write landed. Deleting the account or retrying from here is worse
        // than saying so: recovery belongs server-side.
        return const Err(
          ServerFailure(
            message:
                'Your account was created, but we could not confirm your '
                'profile was saved. Try signing in, or reset your password.',
            debugDetail: 'signUp: profile write timed out',
          ),
        );
      }

      try {
        await firebaseUser.sendEmailVerification().timeout(
          AppConstants.networkTimeout,
        );
      } catch (error) {
        // Remove the account rather than leave one that can never verify.
        await firebaseUser.delete();
        return Err(
          ServerFailure(
            message:
                "We couldn't send your verification email. "
                'Please try signing up again.',
            debugDetail: 'sendEmailVerification: $error',
          ),
        );
      }

      // Sign straight back out so the address must be confirmed first.
      await _auth.signOut();

      return Ok(
        UserEntity(
          id: firebaseUser.uid,
          email: email.trim(),
          fullName: fullName.trim(),
        ),
      );
    } catch (error) {
      return Err(FirebaseErrorMapper.map(error));
    }
  }

  @override
  Future<Result<void>> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth
          .signInWithEmailAndPassword(email: email.trim(), password: password)
          .timeout(AppConstants.networkTimeout);

      if (credential.user == null) {
        return const Err(UnknownFailure(debugDetail: 'signIn: user was null'));
      }

      // Reload to pick up the latest emailVerified value.
      await credential.user!.reload().timeout(AppConstants.networkTimeout);
      final current = _auth.currentUser;
      if (current == null) {
        return const Err(
          UnknownFailure(debugDetail: 'signIn: user gone after reload'),
        );
      }

      var requiresVerification = false;
      try {
        final doc = await _userDoc(
          current.uid,
        ).get().timeout(AppConstants.networkTimeout);
        requiresVerification = doc.data()?['requiresEmailVerification'] == true;
      } catch (error) {
        AppLogger.error('auth', 'verification flag check failed', error);
      }

      if (requiresVerification && !current.emailVerified) {
        await _auth.signOut();
        // Its own failure type, so the login screen can offer to resend
        // instead of string-matching the message (audit H2).
        return Err(EmailNotVerifiedFailure(email: email.trim()));
      }

      return const Ok(null);
    } catch (error) {
      return Err(FirebaseErrorMapper.map(error));
    }
  }

  @override
  Future<Result<void>> signOut() =>
      FirebaseErrorMapper.guard(() => _auth.signOut());

  /// Reports success for any well-formed address, whether or not an account
  /// exists: a distinct "no such user" reply would let an attacker enumerate
  /// which emails are registered.
  @override
  Future<Result<void>> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on firebase_auth.FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' || e.code == 'invalid-email') {
        _revokeSessionsForPasswordResetBestEffort(email);
        return const Ok(null);
      }
      return Err(FirebaseErrorMapper.map(e));
    } catch (error) {
      return Err(FirebaseErrorMapper.map(error));
    }

    // Firebase's own reset page does not revoke existing sessions when the
    // reset completes, so a stolen session would otherwise survive a
    // password reset indefinitely. Revoking at request time closes that.
    _revokeSessionsForPasswordResetBestEffort(email);
    return const Ok(null);
  }

  void _revokeSessionsForPasswordResetBestEffort(String email) {
    // Fire-and-forget: defence in depth, not the primary reset flow. A
    // network hiccup here must never surface as "reset failed".
    unawaited(() async {
      try {
        await SupabaseFunctionsClient.invoke(
          'revoke-sessions-password-reset',
          requireAuth: false,
          body: {'email': email.trim()},
        );
      } catch (_) {
        // Best effort only.
      }
    }());
  }

  @override
  Future<Result<void>> resendVerificationEmail({
    required String email,
    required String password,
  }) => FirebaseErrorMapper.guard(() async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
    await _auth.signOut();
  });

  @override
  Future<Result<void>> updateFinancialProfile({
    int? monthlyIncomeMinor,
    String? currency,
  }) => FirebaseErrorMapper.guard(() async {
    final updates = <String, dynamic>{
      if (monthlyIncomeMinor != null) 'monthlyIncomeMinor': monthlyIncomeMinor,
      if (currency != null) 'currency': currency,
    };
    if (updates.isEmpty) return;
    await _userDoc(_requireUser().uid).update(updates);
  });

  /// Stores the user's name once, as `fullName` (audit H3).
  @override
  Future<Result<void>> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? bio,
  }) => FirebaseErrorMapper.guard(() async {
    final trimmedName = fullName?.trim();
    final updates = <String, dynamic>{
      if (trimmedName != null && trimmedName.isNotEmpty)
        'fullName': trimmedName,
      if (phoneNumber != null) 'phoneNumber': phoneNumber.trim(),
      if (bio != null) 'bio': bio.trim(),
    };
    if (updates.isEmpty) return;

    final user = _requireUser();
    updates['updatedAt'] = FieldValue.serverTimestamp();
    await _userDoc(user.uid).update(updates);

    // Keep the Auth display name in step so a missing profile document
    // still falls back to the right name.
    if (trimmedName != null && trimmedName.isNotEmpty) {
      await user.updateDisplayName(trimmedName);
    }
  });

  @override
  Future<Result<void>> updatePreferences({
    String? currency,
    bool? autoScanReceipts,
    bool? pushNotifications,
    bool? emailReports,
  }) => FirebaseErrorMapper.guard(() async {
    final updates = <String, dynamic>{
      if (currency != null && currency.isNotEmpty) 'currency': currency,
      if (autoScanReceipts != null)
        'preferences.autoScanReceipts': autoScanReceipts,
      if (pushNotifications != null)
        'preferences.pushNotifications': pushNotifications,
      if (emailReports != null) 'preferences.emailReports': emailReports,
    };
    if (updates.isEmpty) return;

    updates['updatedAt'] = FieldValue.serverTimestamp();
    await _userDoc(_requireUser().uid).update(updates);
  });

  @override
  Future<Result<void>> awardOnyxPoints({
    required String reason,
    required String challengeId,
  }) => FirebaseErrorMapper.guard(() async {
    _requireUser();
    await SupabaseFunctionsClient.invoke(
      'award-onyx-points',
      body: {'reason': reason, 'challengeId': challengeId},
    );
  });

  @override
  Future<Result<void>> revokeAllSessions() =>
      FirebaseErrorMapper.guard(() async {
        _requireUser();
        await SupabaseFunctionsClient.invoke('revoke-sessions');
      });

  @override
  Future<Result<void>> updateEmail({
    required String newEmail,
    required String password,
  }) => FirebaseErrorMapper.guard(() async {
    final user = _requireUser();
    final currentEmail = user.email;
    if (currentEmail == null) throw const UnauthorizedFailure();

    // Re-authenticate before a sensitive change.
    await user.reauthenticateWithCredential(
      firebase_auth.EmailAuthProvider.credential(
        email: currentEmail,
        password: password,
      ),
    );
    await user.verifyBeforeUpdateEmail(newEmail.trim());
    await _userDoc(user.uid).update({'email': newEmail.trim()});
  });
}
