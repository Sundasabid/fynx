import '../../core/error/result.dart';
import '../entities/user.dart';

/// Authentication and the signed-in user's own profile.
///
/// Every method returns a [Result]; the data layer maps backend exceptions
/// to `Failure` so nothing above it sees a `DioException` or a status code.
abstract class AuthRepository {
  /// Auth state combined with the user's profile document.
  Stream<UserEntity> get user;

  /// Creates the account, writes the profile, sends a verification email and
  /// signs out again so the address must be confirmed first.
  Future<Result<UserEntity>> signUp({
    required String email,
    required String password,
    required String fullName,
  });

  /// Signs in. Returns an `Err(EmailNotVerifiedFailure)` when the account
  /// exists but its address has not been confirmed.
  Future<Result<void>> signIn({
    required String email,
    required String password,
  });

  Future<Result<void>> signOut();

  /// Updates the figures collected during onboarding.
  Future<Result<void>> updateFinancialProfile({
    int? monthlyIncomeMinor,
    String? currency,
  });

  /// Updates the user's own profile fields (audit H3/H11).
  ///
  /// The name is stored once, as `fullName`: the profile screen used to
  /// write `displayName` while the read looked for `fullName`, so a saved
  /// name never came back. Only the arguments given are written; the
  /// presentation layer must go through here rather than touching the user
  /// document itself.
  Future<Result<void>> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? bio,
  });

  /// Updates the user's app preferences (audit H11).
  Future<Result<void>> updatePreferences({
    String? currency,
    bool? autoScanReceipts,
    bool? pushNotifications,
    bool? emailReports,
  });

  /// Awards Onyx points for a server-validated challenge action
  /// (`challenge_accepted` or `challenge_completed`). The amount is fixed
  /// server-side and the server performs the challenge's state transition in
  /// the same transaction (audit H9), so a client cannot grant itself points.
  Future<Result<void>> awardOnyxPoints({
    required String reason,
    required String challengeId,
  });

  /// Revokes every refresh token for the current user, signing them out
  /// everywhere else — "log out of all devices".
  Future<Result<void>> revokeAllSessions();

  Future<Result<void>> updateEmail({
    required String newEmail,
    required String password,
  });

  /// Always succeeds for a well-formed address, whether or not an account
  /// exists, so the response cannot be used to enumerate registered emails.
  Future<Result<void>> sendPasswordResetEmail(String email);

  Future<Result<void>> resendVerificationEmail({
    required String email,
    required String password,
  });
}
