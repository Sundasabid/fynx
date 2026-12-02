import '../entities/user.dart';

abstract class AuthRepository {
  /// Stream of user authentication state changes combined with user profile data.
  Stream<UserEntity> get user;

  /// Signs up a new user with email and password, creates a Firestore profile,
  /// sends a verification email, and signs them out.
  Future<UserEntity> signUp({
    required String email,
    required String password,
    required String fullName,
  });

  /// Signs in an existing user.
  /// Throws an exception if the email is not verified.
  Future<void> signIn({
    required String email, 
    required String password,
  });

  /// Signs the current user out.
  Future<void> signOut();

  /// Updates the user's financial profile during onboarding.
  Future<void> updateFinancialProfile({
    double? monthlyIncome,
    String? currency,
  });

  /// Awards Onyx points for a specific, server-validated challenge action
  /// (`challenge_accepted` or `challenge_completed`) via the
  /// `awardOnyxPoints` Cloud Function — the amount is fixed server-side and
  /// checked against the referenced challenge's own accepted/completed
  /// state, so the client can no longer award itself an arbitrary amount by
  /// writing `onyxPoints` directly (blocked by firestore.rules).
  Future<void> awardOnyxPoints({
    required String reason,
    required String challengeId,
  });

  /// Revokes every refresh token for the current user (via the
  /// `revokeSessions` Cloud Function), signing them out on every other
  /// device/session — "log out of all devices".
  Future<void> revokeAllSessions();

  /// Updates the user's email address.
  Future<void> updateEmail({
    required String newEmail, 
    required String password,
  });

  /// Sends a password reset email to the given address.
  Future<void> sendPasswordResetEmail(String email);

  /// Resends the verification email.
  Future<void> resendVerificationEmail({
    required String email,
    required String password,
  });

  // Note: Google Sign-In is intentionally ignored in this implementation.
}
