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

  /// Updates the user's Onyx points.
  Future<void> updateOnyxPoints(int amount);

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
