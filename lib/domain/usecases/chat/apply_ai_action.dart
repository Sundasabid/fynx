import 'package:uuid/uuid.dart';

import '../../../core/error/result.dart';
import '../../../core/money/money.dart';
import '../../entities/ai_action.dart';
import '../../entities/budget.dart';
import '../../entities/transaction.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/transaction_repository.dart';

/// Carries out a change the user has approved.
///
/// This is the only place an [AiAction] turns into a write, and it is reached
/// only after the confirmation sheet has returned true (audit C2). Keeping it
/// here rather than in the chat repository matters: a repository answers for
/// one kind of data, and these four actions touch three. The orchestration is
/// business logic, so it lives in a use case (CLAUDE.md §2C).
///
/// Each action goes through the ordinary write path — the same endpoints the
/// screens use — so the server applies the same rules to an approved proposal
/// as to anything a person typed. The assistant gets no shortcut.
class ApplyAiAction {
  const ApplyAiAction({
    required TransactionRepository transactions,
    required BudgetRepository budgets,
    required AuthRepository auth,
    Uuid uuid = const Uuid(),
  }) : _transactions = transactions,
       _budgets = budgets,
       _auth = auth,
       _uuid = uuid;

  final TransactionRepository _transactions;
  final BudgetRepository _budgets;
  final AuthRepository _auth;
  final Uuid _uuid;

  /// Runs [action], answering with the line to put in the transcript.
  ///
  /// The text is built here, from the values that were actually written,
  /// rather than taken from the model: "Added ₨450.50 to Dining" should be a
  /// report of what happened, not a restatement of what was asked for.
  Future<Result<String>> call(AiAction action) async {
    return switch (action) {
      AddTransactionAction() => _addTransaction(action),
      DeleteTransactionAction() => _deleteTransaction(action),
      AddBudgetAction() => _addBudget(action),
      UpdateIncomeAction() => _updateIncome(action),
    };
  }

  Future<Result<String>> _addTransaction(AddTransactionAction action) async {
    final written = await _transactions.addTransaction(
      TransactionEntity(
        // Generated on the device so the write can be retried without
        // creating a second row (CLAUDE.md §8).
        id: _uuid.v4(),
        merchant: action.merchant,
        category: action.category,
        amountMinor: action.amountMinor,
        dateTime: DateTime.now(),
        paymentMethod: 'Cash',
        isIncome: action.isIncome,
        source: TransactionSource.ai,
      ),
    );

    if (written case Err(:final failure)) return Err(failure);

    return Ok(
      '${action.isIncome ? 'Added income of' : 'Logged'} '
      '${Money.format(action.amountMinor)} under ${action.category}.',
    );
  }

  Future<Result<String>> _deleteTransaction(
    DeleteTransactionAction action,
  ) async {
    final removed = await _transactions.deleteTransaction(action.transactionId);
    if (removed case Err(:final failure)) return Err(failure);

    return Ok(
      'Deleted the ${Money.format(action.amountMinor)} entry for '
      '${action.merchant}.',
    );
  }

  Future<Result<String>> _addBudget(AddBudgetAction action) async {
    final written = await _budgets.saveBudget(
      BudgetEntity(
        id: _uuid.v4(),
        category: action.category,
        limitMinor: action.limitMinor,
        // Not carried over from any existing budget for the category: what
        // has been spent is the server's to compute from the ledger, and a
        // figure sent from here would be a guess at it (audit C5).
        spentMinor: 0,
      ),
    );

    if (written case Err(:final failure)) return Err(failure);

    return Ok(
      'Set a ${Money.format(action.limitMinor)} monthly budget for '
      '${action.category}.',
    );
  }

  Future<Result<String>> _updateIncome(UpdateIncomeAction action) async {
    final written = await _auth.updateFinancialProfile(
      monthlyIncomeMinor: action.monthlyIncomeMinor,
    );

    if (written case Err(:final failure)) return Err(failure);

    return Ok(
      'Updated your monthly income to '
      '${Money.format(action.monthlyIncomeMinor)}.',
    );
  }
}
