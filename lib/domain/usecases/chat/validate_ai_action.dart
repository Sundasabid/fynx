// lib/domain/usecases/chat/validate_ai_action.dart
//
// Turns a raw Gemini function call into a validated [AiAction], or refuses
// it with a reason (audit C2).
//
// Everything the model returns is untrusted input. Before this existed the
// chat repository did `args['amount'] as num` and `args['category'] as
// String` directly: a wrong type threw, a negative or absurd amount was
// written as-is, and a category the user had never created was accepted.
// The SMS path already clamped its AI output
// (forwarded_sms_repository_impl.dart); the chat path did not.
//
// Pure Dart and side-effect free, so every rule below is unit tested
// without a network, a model or a database.

import '../../entities/ai_action.dart';
import '../../entities/transaction.dart';
import '../../../core/money/money.dart';

/// Result of validating one tool call.
sealed class AiActionValidation {
  const AiActionValidation();
}

/// The call is safe to show to the user for confirmation.
final class AiActionAccepted extends AiActionValidation {
  final AiAction action;
  const AiActionAccepted(this.action);
}

/// The call was refused. [reason] is user-facing: it is shown in the chat
/// and handed back to the model so it can correct itself.
final class AiActionRejected extends AiActionValidation {
  final String reason;
  const AiActionRejected(this.reason);
}

class AiActionValidator {
  const AiActionValidator._();

  /// Upper bound on a single transaction or budget, in minor units —
  /// 10,000,000 of the currency's major unit, matching the limit the SMS
  /// parser already rejects above (forwarded_sms_repository_impl.dart).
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

  static AiActionValidation validate({
    required String toolName,
    required Map<String, dynamic> args,
    required List<String> allowedCategories,
    required List<TransactionEntity> transactions,
  }) {
    switch (toolName) {
      case 'add_transaction':
        return _addTransaction(args, allowedCategories);
      case 'delete_transaction':
        return _deleteTransaction(args, transactions);
      case 'add_budget':
        return _addBudget(args, allowedCategories);
      case 'update_income':
        return _updateIncome(args);
      default:
        return const AiActionRejected(
          "I tried to use a tool that isn't available, so I didn't change anything.",
        );
    }
  }

  // -------------------------------------------------------------------
  // Tools
  // -------------------------------------------------------------------

  static AiActionValidation _addTransaction(
    Map<String, dynamic> args,
    List<String> allowedCategories,
  ) {
    final amountMinor = _amountMinor(args['amount']);
    if (amountMinor == null) return _badAmount;

    final category = _category(args['category'], allowedCategories);
    if (category == null) return _badCategory(allowedCategories);

    final isIncome = args['isIncome'];
    if (isIncome is! bool) {
      return const AiActionRejected(
        "I couldn't tell whether that was income or an expense, so I didn't add it.",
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

  static AiActionValidation _deleteTransaction(
    Map<String, dynamic> args,
    List<TransactionEntity> transactions,
  ) {
    final id = args['id'];
    if (id is! String || id.trim().isEmpty) {
      return const AiActionRejected(
        "I didn't get a transaction to delete, so nothing was removed.",
      );
    }

    // Must exist in the data actually loaded for this user. This is the
    // check that stops a model-invented or injected id from reaching
    // the write endpoints, where the only remaining guard is the server's
    // own validation.
    TransactionEntity? target;
    for (final tx in transactions) {
      if (tx.id == id) {
        target = tx;
        break;
      }
    }
    if (target == null) {
      return const AiActionRejected(
        "I couldn't find that transaction in your records, so nothing was removed.",
      );
    }

    return AiActionAccepted(
      DeleteTransactionAction(
        transactionId: target.id,
        merchant: _merchant(target.merchant),
        amountMinor: target.amountMinor,
        isIncome: target.isIncome,
      ),
    );
  }

  static AiActionValidation _addBudget(
    Map<String, dynamic> args,
    List<String> allowedCategories,
  ) {
    final limitMinor = _amountMinor(args['limit']);
    if (limitMinor == null) return _badAmount;

    final category = _category(args['category'], allowedCategories);
    if (category == null) return _badCategory(allowedCategories);

    return AiActionAccepted(
      AddBudgetAction(category: category, limitMinor: limitMinor),
    );
  }

  static AiActionValidation _updateIncome(Map<String, dynamic> args) {
    final raw = args['monthlyIncome'];
    if (raw is! num || !raw.isFinite) {
      return const AiActionRejected(
        "That income figure didn't look like a number, so I left it unchanged.",
      );
    }
    final incomeMinor = Money.fromMajor(raw);
    // Zero is allowed: it is how a user clears the figure.
    if (incomeMinor < 0 || incomeMinor > maxMonthlyIncomeMinor) {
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

  static AiActionRejected _badCategory(List<String> allowedCategories) {
    if (allowedCategories.isEmpty) {
      return const AiActionRejected(
        "Your categories haven't loaded yet, so I didn't save anything. "
        'Please try again in a moment.',
      );
    }
    return AiActionRejected(
      "I couldn't match that to one of your categories, so I didn't save "
      'anything. You currently have: ${allowedCategories.join(', ')}.',
    );
  }

  /// Positive, finite and within [maxAmountMinor], as minor units; null
  /// when any of that fails.
  ///
  /// The model writes major units — `450.5` means 450.50 — so the figure is
  /// converted here, at the edge. Unlike a figure the user typed, a third
  /// decimal place is rounded rather than refused: the model's precision is
  /// not a signal of intent, and refusing would only make it guess again.
  static int? _amountMinor(Object? raw) {
    if (raw is! num || !raw.isFinite) return null;
    final minor = Money.fromMajor(raw);
    if (minor <= 0 || minor > maxAmountMinor) return null;
    return minor;
  }

  /// Matches [raw] against the user's own categories, ignoring case and
  /// surrounding whitespace, and returns the user's canonical spelling —
  /// never the model's. Null when there is no match.
  static String? _category(Object? raw, List<String> allowedCategories) {
    if (raw is! String) return null;
    final needle = raw.trim().toLowerCase();
    if (needle.isEmpty) return null;

    for (final allowed in allowedCategories) {
      if (allowed.trim().toLowerCase() == needle) return allowed;
    }
    return null;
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
