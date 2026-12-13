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
// without a network, a model or Firestore.

import '../../entities/ai_action.dart';
import '../../entities/transaction.dart';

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

  /// Upper bound on a single transaction or budget, matching the limit the
  /// SMS parser already rejects above
  /// (forwarded_sms_repository_impl.dart: `amount > 10000000`).
  static const double maxAmount = 10000000;

  /// Monthly income is a larger quantity than one transaction, but still
  /// bounded — an unbounded value silently breaks every budget percentage,
  /// insight and credit-score factor derived from it.
  static const double maxMonthlyIncome = 100000000;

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
    final amount = _amount(args['amount']);
    if (amount == null) return _badAmount;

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
        amount: amount,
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
    // Firestore, where the only remaining guard would be the security rules.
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
        amount: target.amount,
        isIncome: target.isIncome,
      ),
    );
  }

  static AiActionValidation _addBudget(
    Map<String, dynamic> args,
    List<String> allowedCategories,
  ) {
    final limit = _amount(args['limit']);
    if (limit == null) return _badAmount;

    final category = _category(args['category'], allowedCategories);
    if (category == null) return _badCategory(allowedCategories);

    return AiActionAccepted(AddBudgetAction(category: category, limit: limit));
  }

  static AiActionValidation _updateIncome(Map<String, dynamic> args) {
    final raw = args['monthlyIncome'];
    if (raw is! num || !raw.isFinite) {
      return const AiActionRejected(
        "That income figure didn't look like a number, so I left it unchanged.",
      );
    }
    final income = raw.toDouble();
    // Zero is allowed: it is how a user clears the figure.
    if (income < 0 || income > maxMonthlyIncome) {
      return const AiActionRejected(
        "That income figure looked out of range, so I left it unchanged.",
      );
    }

    return AiActionAccepted(UpdateIncomeAction(monthlyIncome: income));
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

  /// Positive, finite and within [maxAmount]; null when any of that fails.
  static double? _amount(Object? raw) {
    if (raw is! num || !raw.isFinite) return null;
    final value = raw.toDouble();
    if (value <= 0 || value > maxAmount) return null;
    return value;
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
