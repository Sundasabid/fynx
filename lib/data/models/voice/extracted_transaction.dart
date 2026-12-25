import '../../../core/error/failures.dart';

/// What the server heard in a voice note.
///
/// Only the amount is guaranteed: the server refuses a recording it could not
/// get an amount out of, because that is the one figure a person would accept
/// without re-reading it. Everything else is what was made out, and null means
/// "nothing was said about this" — the review screen leaves such a field blank
/// rather than filling it with a guess.
///
/// Nothing here is written anywhere until the person confirms it.
class ExtractedTransaction {
  const ExtractedTransaction({
    required this.transcript,
    required this.amountMinor,
    required this.isIncome,
    required this.confidence,
    this.merchant,
    this.categoryGuess,
    this.paymentMethodGuess,
    this.dateTime,
    this.notes,
  });

  /// Exactly what was said, in the language it was said in.
  ///
  /// Shown to the person so they can see what the server worked from. It is
  /// their own words, so it is displayed as text and never acted on.
  final String transcript;

  /// Paise, as a whole number, like every other amount in the app.
  final int amountMinor;

  /// One of the user's own category names, or null when the model named one
  /// they do not have. The server checks it against their list, so this never
  /// introduces a new category.
  final String? categoryGuess;

  /// Free text as spoken ("easypaisa", "cash"). The review screen clamps it
  /// against the app's own payment options before it reaches a form field.
  final String? paymentMethodGuess;

  final String? merchant;

  /// The date that was mentioned, already parsed and sanity-checked by the
  /// server. Null when none was said, which is the common case: the review
  /// screen then defaults to today.
  final DateTime? dateTime;

  final String? notes;

  /// 0.0–1.0, for how clearly the fields that *were* found could be made out.
  /// Fields nobody mentioned do not lower it.
  final double confidence;

  factory ExtractedTransaction.fromJson(Map<String, dynamic> json) {
    // The amount is read strictly. A voice note whose amount did not survive
    // the trip is not something to show with a blank or a zero in the field:
    // that is how a wrong figure gets confirmed by someone who was only
    // checking the merchant.
    final amountMinor = json['amountMinor'];
    if (amountMinor is! int) {
      throw ServerFailure(
        debugDetail:
            'voice extraction amountMinor was ${amountMinor.runtimeType}',
      );
    }

    return ExtractedTransaction(
      transcript: json['transcript'] as String? ?? '',
      amountMinor: amountMinor,
      merchant: json['merchant'] as String?,
      categoryGuess: json['category'] as String?,
      paymentMethodGuess: json['paymentMethod'] as String?,
      dateTime: _parseDate(json['dateTime']),
      isIncome: json['isIncome'] as bool? ?? false,
      notes: json['notes'] as String?,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
    );
  }

  /// True when money came in rather than went out.
  final bool isIncome;

  static DateTime? _parseDate(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    // A date the server already checked, so a failure here means the wire
    // format changed, not that someone said something odd. Null rather than
    // a throw: the screen defaults to today and the person can see the date.
    return DateTime.tryParse(raw)?.toLocal();
  }
}
