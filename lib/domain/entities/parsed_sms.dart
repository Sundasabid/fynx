import 'package:equatable/equatable.dart';

/// What the server read out of one forwarded bank SMS.
///
/// A typed value, not a `Map<String, dynamic>`. The repository used to hand
/// the decoded JSON straight to the screen and to the background capture
/// service, and both read keys that the API does not send: `merchantName` for
/// `merchant`, `amount` for `amountMinor`, `date` for `dateTime`. Every miss
/// read as null. The review screen therefore showed "Unknown Merchant", zero
/// rupees and today's date for every message, and the background service threw
/// on `parsed['amount'] as num` and queued the message for a retry that would
/// throw again — so SMS capture never once worked (CLAUDE.md §5, never-ignore
/// rule 10).
///
/// Every field here has already been checked on the server against this user's
/// own categories and a plausible amount and date (audit H4), so a screen can
/// show them as they are.
class ParsedSms extends Equatable {
  const ParsedSms({
    required this.merchant,
    required this.category,
    required this.amountMinor,
    required this.dateTime,
    required this.isIncome,
  });

  final String merchant;

  /// One of the user's own category names: the server refuses an answer it
  /// cannot match rather than inventing one.
  final String category;

  /// Paise, as a whole number, like every other amount in the app.
  ///
  /// Minor units all the way from the API. Treating this as rupees — which
  /// both callers did, via `Money.fromMajor` — multiplies it by a hundred.
  final int amountMinor;

  final DateTime dateTime;

  final bool isIncome;

  @override
  List<Object?> get props => [
    merchant,
    category,
    amountMinor,
    dateTime,
    isIncome,
  ];
}
