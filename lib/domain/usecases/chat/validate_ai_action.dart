// lib/domain/usecases/chat/validate_ai_action.dart
//
// Reads a proposal from the server into a validated [AiAction], or refuses it
// with a reason (audit C2).
//
// The server has already checked the proposal against the user's real
// categories and their real transactions — a stronger check than this file
// could make, since it holds the data. So this is not that check repeated: it
// is the app reading the wire shape *strictly*, and keeping its own bounds on
// the two figures that end up in front of someone with a Confirm button under
// them.
//
// Reading strictly is the point. The alternative — `args['amountMinor'] as
// int`, with a default when it is missing — is what this replaced: a wrong
// type threw from inside a build, and a missing field became a zero that
// looked like a real figure in the confirmation sheet.
//
// Pure Dart and side-effect free, so every rule below is unit tested without
// a network, a model or a database.

import '../../entities/ai_action.dart';
import '../../../core/money/money.dart';

/// Result of reading one proposal.
sealed class AiActionValidation {
  const AiActionValidation();
}

/// The proposal is safe to show to the user for confirmation.
final class AiActionAccepted extends AiActionValidation {
  final AiAction action;
  const AiActionAccepted(this.action);
}

/// The proposal was refused. [reason] is user-facing: it is shown in the chat
/// in place of the confirmation sheet.
final class AiActionRejected extends AiActionValidation {
  final String reason;
  const AiActionRejected(this.reason);
}

class AiActionValidator {
  const AiActionValidator._();

  /// Upper bound on a single transaction or budget, in minor units —
  /// 10,000,000 of the currency's major unit, matching the limit the SMS
  /// parser rejects above and the server's own ceiling.
  static const int maxAmountMinor = 10000000 * Money.minorUnitsPerMajor;

  /// Monthly income is a larger quantity than one transaction, but still
  /// bounded — an unbounded value silently breaks every budget percentage,
  /// insight and credit-score factor derived from it.
  static const int maxMonthlyIncomeMinor =
      100000000 * Money.minorUnitsPerMajor;

  /// Merchant text is echoed back into the next prompt's context block, so
  /// it is length-capped and stripped of line breaks that could be used to
  /// forge extra context lines.
  static const int maxMerchantLength = 60;

  static const String defaultMerchant = 'Added by Fynx AI';

  /// Reads one proposal.
  ///
  /// [args] is the proposal as it arrived, minus its `tool` field: a map of
  /// values that have been validated on the server but not yet checked by
  /// this app against the types it is about to use them as.
  static AiActionValidation readProposal({
    required String toolName,
    required Map<String, dynamic> args,
  }) {
    switch (toolName) {
      case 'add_transaction':
        return _addTransaction(args);
      case 'delete_transaction':
        return _deleteTransaction(args);
      case 'add_budget':
        return _addBudget(args);
      case 'update_income':
        return _updateIncome(args);
      default:
        return const AiActionRejected(
          "I tried to use a tool that isn't available, so I didn't change "
          'anything.',
        );
    }
  }

  // -------------------------------------------------------------------
  // Tools
  // -------------------------------------------------------------------

  static AiActionValidation _addTransaction(Map<String, dynamic> args) {
    final amountMinor = _amountMinor(args['amountMinor']);
    if (amountMinor == null) return _badAmount;

    final category = _category(args['category']);
    if (category == null) return _badCategory;

    final isIncome = args['isIncome'];
    if (isIncome is! bool) {
      return const AiActionRejected(
        "I couldn't tell whether that was income or an expense, so I didn't "
        'add it.',
      );
    }

    return AiActionAccepted(
      AddTransactionAction(
        amountMinor: amountMinor,
        category: category,
        isIncome: isIncome,
        merchant: _merchant(args['merchant']),
      ),
    );
  }

  static AiActionValidation _deleteTransaction(Map<String, dynamic> args) {
    final id = args['transactionId'];
    if (id is! String || id.trim().isEmpty) {
      return const AiActionRejected(
        "I didn't get a transaction to delete, so nothing was removed.",
      );
    }

    // The amount and the merchant are the row as the server read it, not as
    // the model described it, so the sheet shows the real figures. A missing
    // one is refused rather than defaulted: "Delete this transaction?" over a
    // blank amount is a confirmation nobody can give meaningfully.
    final amountMinor = _amountMinor(args['amountMinor']);
    if (amountMinor == null) return _badAmount;

    final isIncome = args['isIncome'];
    if (isIncome is! bool) {
      return const AiActionRejected(
        "I couldn't read that transaction properly, so nothing was removed.",
      );
    }

    return AiActionAccepted(
      DeleteTransactionAction(
        transactionId: id.trim(),
        merchant: _merchant(args['merchant']),
        amountMinor: amountMinor,
        isIncome: isIncome,
      ),
    );
  }

  static AiActionValidation _addBudget(Map<String, dynamic> args) {
    final limitMinor = _amountMinor(args['limitMinor']);
    if (limitMinor == null) return _badAmount;

    final category = _category(args['category']);
    if (category == null) return _badCategory;

    return AiActionAccepted(
      AddBudgetAction(category: category, limitMinor: limitMinor),
    );
  }

  static AiActionValidation _updateIncome(Map<String, dynamic> args) {
    final incomeMinor = args['monthlyIncomeMinor'];
    // Zero is allowed: it is how a user clears the figure.
    if (incomeMinor is! int ||
        incomeMinor < 0 ||
        incomeMinor > maxMonthlyIncomeMinor) {
      return const AiActionRejected(
        "That income figure looked out of range, so I left it unchanged.",
      );
    }

    return AiActionAccepted(
      UpdateIncomeAction(monthlyIncomeMinor: incomeMinor),
    );
  }

  // -------------------------------------------------------------------
  // Field rules
  // -------------------------------------------------------------------

  static const _badAmount = AiActionRejected(
    "That amount didn't look right, so I didn't save anything.",
  );

  static const _badCategory = AiActionRejected(
    "I couldn't match that to one of your categories, so I didn't save "
    'anything.',
  );

  /// Positive, a whole number of minor units, and within [maxAmountMinor];
  /// null when any of that fails.
  ///
  /// `int`, not `num`: the server sends paise as a whole number, so a double
  /// here means the two sides disagree about the unit — which is exactly the
  /// mistake that turns ₨450.50 into ₨4.50 or ₨45,050.
  static int? _amountMinor(Object? raw) {
    if (raw is! int) return null;
    if (raw <= 0 || raw > maxAmountMinor) return null;
    return raw;
  }

  /// The category name, trimmed. The server has already matched it against
  /// the user's own list and sent back their spelling, so there is nothing to
  /// match here — only something to check is present.
  ///
  /// Not re-checked against a local list on purpose: the app's copy can be
  /// stale, and refusing a change the server accepted would block a
  /// legitimate one over a cache.
  static String? _category(Object? raw) {
    if (raw is! String) return null;
    final name = raw.trim();
    return name.isEmpty ? null : name;
  }

  /// Collapses whitespace, strips control characters and caps the length.
  /// Falls back to [defaultMerchant] when there is nothing usable, so this
  /// never rejects a transaction over a cosmetic field.
  static String _merchant(Object? raw) {
    if (raw is! String) return defaultMerchant;

    final cleaned = raw
        .replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.isEmpty) return defaultMerchant;
    if (cleaned.length <= maxMerchantLength) return cleaned;
    return cleaned.substring(0, maxMerchantLength).trim();
  }
}
