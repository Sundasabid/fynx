/// Shared client-side input validation for auth forms.
///
/// These are UX-layer checks only — Firebase Auth still validates email
/// format and its own 6-character minimum server-side regardless of what
/// happens here.
class Validators {
  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9.!#$%&*+/=?^_`{|}~-]+@[a-zA-Z0-9]'
    r'(?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?'
    r'(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$',
  );

  static bool isValidEmail(String email) => _emailRegex.hasMatch(email.trim());

  /// Returns null when [password] meets the minimum strength bar, otherwise
  /// a user-facing message describing the first unmet requirement.
  static String? passwordStrengthError(String password) {
    if (password.length < 8) return 'Password must be at least 8 characters.';
    if (!password.contains(RegExp(r'[A-Z]'))) {
      return 'Password must include at least one uppercase letter.';
    }
    if (!password.contains(RegExp(r'[a-z]'))) {
      return 'Password must include at least one lowercase letter.';
    }
    if (!password.contains(RegExp(r'[0-9]'))) {
      return 'Password must include at least one number.';
    }
    return null;
  }
}
