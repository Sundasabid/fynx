// lib/domain/entities/ai_action.dart
//
// A financial change the AI assistant has asked to make, after its
// arguments have been validated and before the user has approved it
// (audit C2).
//
// The chat assistant can add and delete transactions, set budgets and
// rewrite monthly income. Those tool calls used to run straight from the
// model's output with unchecked casts and no confirmation step, which made
// them reachable through text the user never wrote — a merchant name on an
// AI-parsed SMS or receipt ends up in the prompt context. Turning a tool
// call into one of these objects first gives two things: a shape that
// cannot hold an invalid value (see AiActionValidator), and something the
// UI can describe to the user before anything is written.
//
// Pure Dart: no Flutter. The confirmation UI lives in the presentation
// layer and is reached through [AiActionConfirmer].

import 'package:equatable/equatable.dart';

import 'package:penny/core/money/money.dart';

/// One "field: value" line shown in the confirmation prompt.
class AiActionDetail extends Equatable {
  final String label;
  final String value;

  const AiActionDetail(this.label, this.value);

  @override
  List<Object?> get props => [label, value];
}

/// A validated, not-yet-executed change requested by the assistant.
sealed class AiAction extends Equatable {
  const AiAction();

  /// Short imperative headline, e.g. "Log this expense?".
  String get title;

  /// Label for the affirmative button, e.g. "Add expense".
  String get confirmLabel;

  /// Exactly what will change, for the user to check before approving.
  List<AiActionDetail> get details;

  /// True when the change destroys data, so the UI can style it as such.
  bool get isDestructive => false;

  /// Name reported back to the model, matching the tool it called.
  String get toolName;
}

final class AddTransactionAction extends AiAction {
  /// In minor units (paise), as the validator parsed it. See [Money].
  final int amountMinor;
  final String category;
  final bool isIncome;
  final String merchant;

  const AddTransactionAction({
    required this.amountMinor,
    required this.category,
    required this.isIncome,
    required this.merchant,
  });

  @override
  String get toolName => 'add_transaction';

  @override
  String get title => isIncome ? 'Log this income?' : 'Log this expense?';

  @override
  String get confirmLabel => isIncome ? 'Add income' : 'Add expense';

  @override
  List<AiActionDetail> get details => [
    AiActionDetail('Amount', Money.format(amountMinor)),
    AiActionDetail('Type', isIncome ? 'Income' : 'Expense'),
    AiActionDetail('Category', category),
    AiActionDetail('Merchant', merchant),
  ];

  @override
  List<Object?> get props => [amountMinor, category, isIncome, merchant];
}

final class DeleteTransactionAction extends AiAction {
  final String transactionId;
  final String merchant;

  /// In minor units (paise). See [Money].
  final int amountMinor;
  final bool isIncome;

  const DeleteTransactionAction({
    required this.transactionId,
    required this.merchant,
    required this.amountMinor,
    required this.isIncome,
  });

  @override
  String get toolName => 'delete_transaction';

  @override
  String get title => 'Delete this transaction?';

  @override
  String get confirmLabel => 'Delete';

  @override
  bool get isDestructive => true;

  @override
  List<AiActionDetail> get details => [
    AiActionDetail('Merchant', merchant),
    AiActionDetail('Amount', Money.format(amountMinor)),
    AiActionDetail('Type', isIncome ? 'Income' : 'Expense'),
  ];

  @override
  List<Object?> get props => [transactionId, merchant, amountMinor, isIncome];
}

final class AddBudgetAction extends AiAction {
  final String category;

  /// In minor units (paise). See [Money].
  final int limitMinor;

  const AddBudgetAction({required this.category, required this.limitMinor});

  @override
  String get toolName => 'add_budget';

  @override
  String get title => 'Set this budget?';

  @override
  String get confirmLabel => 'Set budget';

  @override
  List<AiActionDetail> get details => [
    AiActionDetail('Category', category),
    AiActionDetail('Monthly limit', Money.format(limitMinor)),
  ];

  @override
  List<Object?> get props => [category, limitMinor];
}

final class UpdateIncomeAction extends AiAction {
  /// In minor units (paise). See [Money].
  final int monthlyIncomeMinor;

  const UpdateIncomeAction({required this.monthlyIncomeMinor});

  @override
  String get toolName => 'update_income';

  @override
  String get title => 'Update your monthly income?';

  @override
  String get confirmLabel => 'Update income';

  /// Not destructive in the delete sense, but it is the number the budget,
  /// insight and credit-score features all key off, so flag it for emphasis.
  @override
  bool get isDestructive => true;

  @override
  List<AiActionDetail> get details => [
    AiActionDetail('New monthly income', Money.format(monthlyIncomeMinor)),
  ];

  @override
  List<Object?> get props => [monthlyIncomeMinor];
}

/// Asks the user to approve [action]; resolves true only on explicit
/// approval. Supplied by the presentation layer and passed down through the
/// bloc, so no layer below it has to know what a dialog is.
///
/// Treat anything other than `true` — including a dismissed dialog or a
/// missing confirmer — as a refusal.
typedef AiActionConfirmer = Future<bool> Function(AiAction action);
