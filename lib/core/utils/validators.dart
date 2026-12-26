import '../money/money.dart';

/// Shared client-side input validation.
///
/// These are UX-layer checks only — the server validates everything again,
/// and its answer wins (CLAUDE.md §9). They exist so the user hears about a
/// typo before a round trip, not so the server can trust them.
///
/// Every method returns null when the value is acceptable and a user-facing
/// message otherwise, which is exactly [FormFieldValidator]'s contract, so
/// they drop straight into `validator:`.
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

  // ------------------------------------------------- form field rules ---

  /// A value had to be given.
  ///
  /// [label] is written into the message, so it reads as the field's own
  /// sentence: `notEmpty(v, label: 'A merchant name')` → "A merchant name is
  /// required."
  static String? notEmpty(String? value, {String label = 'This field'}) =>
      (value == null || value.trim().isEmpty) ? '$label is required.' : null;

  /// A well-formed email address.
  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'An email address is required.';
    if (!isValidEmail(trimmed)) return 'Enter a valid email address.';
    return null;
  }

  /// A password strong enough to sign up with.
  ///
  /// Only for choosing one. A sign-in field uses [passwordGiven]: an account
  /// made before these rules must still be able to log in, and telling someone
  /// their existing password is too weak at the sign-in screen helps nobody.
  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) return 'A password is required.';
    return passwordStrengthError(value);
  }

  /// A password was typed, with nothing said about its strength.
  static String? passwordGiven(String? value) =>
      (value == null || value.isEmpty) ? 'Your password is required.' : null;

  /// [value] repeats [original].
  static String? matchesPassword(String? value, String original) {
    if (value == null || value.isEmpty) return 'Confirm your password.';
    if (value != original) return 'The two passwords do not match.';
    return null;
  }

  /// A person's or thing's name.
  static String? name(
    String? value, {
    String label = 'A name',
    int minimum = 2,
    int maximum = 60,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '$label is required.';
    if (trimmed.length < minimum) {
      return '$label must be at least $minimum characters.';
    }
    if (trimmed.length > maximum) {
      return '$label must be $maximum characters or fewer.';
    }
    return null;
  }

  /// An amount of money, as typed in major units.
  ///
  /// Delegates the shape to [Money.tryParse], so a field and the value it
  /// produces can never disagree about what counts as a number. Rejects zero
  /// and negatives: every amount field in Fynx asks "how much", and the
  /// direction is the screen's business, not the user's.
  static String? amount(String? value, {String label = 'An amount'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return '$label is required.';
    final minor = Money.tryParse(trimmed);
    if (minor == null) {
      return 'Enter an amount like 250 or 250.50.';
    }
    if (minor <= 0) return '$label must be more than zero.';
    return null;
  }

  /// An amount that may be left blank, and must be valid when it is not.
  static String? optionalAmount(String? value, {String label = 'An amount'}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    return amount(trimmed, label: label);
  }

  /// A day of the month a recurring charge falls on.
  ///
  /// Capped at 28, not 31: a subscription set to the 30th has no date in
  /// February, and silently moving it is worse than not offering it.
  static String? dayOfMonth(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'A billing day is required.';
    final day = int.tryParse(trimmed);
    if (day == null) return 'Enter a day as a number.';
    if (day < 1 || day > 28) return 'Enter a day between 1 and 28.';
    return null;
  }

  /// Free text with a ceiling, such as a note or description.
  static String? maxLength(
    String? value, {
    required int maximum,
    String label = 'This field',
  }) {
    final length = value?.trim().length ?? 0;
    return length > maximum
        ? '$label must be $maximum characters or fewer.'
        : null;
  }
}
