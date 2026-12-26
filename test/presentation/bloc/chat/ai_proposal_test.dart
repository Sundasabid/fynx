import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/domain/entities/ai_action.dart';
import 'package:penny/domain/entities/ai_chat_turn.dart';
import 'package:penny/domain/entities/budget.dart';
import 'package:penny/domain/entities/chat_message.dart';
import 'package:penny/domain/entities/chat_session.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/domain/repositories/budget_repository.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/domain/usecases/chat/apply_ai_action.dart';
import 'package:penny/domain/repositories/chat_repository.dart';
import 'package:penny/presentation/bloc/chat/chat_bloc.dart';
import 'package:penny/presentation/bloc/chat/chat_event.dart';
import 'package:penny/presentation/bloc/chat/chat_state.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/in_memory_transaction_repository.dart';

/// Audit C2: the assistant may ask to change the user's money, and only an
/// explicit approval turns that request into a write.
///
/// The order is what these tests pin. Everything else about the feature could
/// be rebuilt from the code; "ask first" is the property that, once broken,
/// looks exactly like working software.
void main() {
  late _FakeChatRepository chat;
  late InMemoryTransactionRepository transactions;
  late _FakeBudgetRepository budgets;
  late _FakeAuthRepository auth;

  setUp(() {
    chat = _FakeChatRepository();
    transactions = InMemoryTransactionRepository();
    budgets = _FakeBudgetRepository();
    auth = _FakeAuthRepository();
  });

  ChatBloc buildBloc() => ChatBloc(
    chatRepository: chat,
    applyAiAction: ApplyAiAction(
      transactions: transactions,
      budgets: budgets,
      auth: auth,
    ),
  );

  const proposal = AddTransactionAction(
    amountMinor: 50000,
    category: 'Dining',
    isIncome: false,
    merchant: 'Student Biryani',
  );

  /// A bloc already in a session, so `_onSendMessage` has somewhere to write.
  ChatState seeded() => ChatState.initial().copyWith(
    currentSessionId: 's1',
    sessions: [
      ChatSession(
        id: 's1',
        title: 'Chat',
        messages: const [],
        updatedAt: DateTime.utc(2026, 12, 25),
      ),
    ],
  );

  blocTest<ChatBloc, ChatState>(
    'a proposal is put to the user before anything is written',
    build: () {
      chat.turn = AiChatTurn(
        message: _model(proposal.title),
        proposal: proposal,
      );
      return buildBloc();
    },
    seed: seeded,
    act: (bloc) => bloc.add(
      SendMessageRequested(
        message: 'Log 500 on dinner',
        confirmAction: (action) async {
          // Nothing may have been written by the time the sheet is shown.
          expect(transactions.stored, isEmpty);
          return true;
        },
      ),
    ),
    verify: (_) {
      expect(transactions.stored, hasLength(1));
      expect(transactions.stored.single.amountMinor, 50000);
      expect(transactions.stored.single.category, 'Dining');
      // Kept distinct from a manual entry, so the row stays identifiable.
      expect(transactions.stored.single.source, TransactionSource.ai);
    },
  );

  blocTest<ChatBloc, ChatState>(
    'declining writes nothing and says so',
    build: () {
      chat.turn = AiChatTurn(
        message: _model(proposal.title),
        proposal: proposal,
      );
      return buildBloc();
    },
    seed: seeded,
    act: (bloc) => bloc.add(
      SendMessageRequested(
        message: 'Log 500 on dinner',
        confirmAction: (_) async => false,
      ),
    ),
    verify: (bloc) {
      expect(transactions.stored, isEmpty);
      expect(bloc.state.messages.last.text, contains('left everything'));
    },
  );

  blocTest<ChatBloc, ChatState>(
    'with no confirmer at all, nothing is written',
    // The safe default: an unanswered proposal is not an approved one. A
    // headless caller — a test, a background task, a screen that has gone
    // away — must not be treated as a person saying yes.
    build: () {
      chat.turn = AiChatTurn(
        message: _model(proposal.title),
        proposal: proposal,
      );
      return buildBloc();
    },
    seed: seeded,
    act: (bloc) => bloc.add(SendMessageRequested(message: 'Log 500')),
    verify: (_) => expect(transactions.stored, isEmpty),
  );

  blocTest<ChatBloc, ChatState>(
    'a plain answer never reaches the confirmer',
    build: () {
      chat.turn = AiChatTurn(message: _model('You spent less this week.'));
      return buildBloc();
    },
    seed: seeded,
    act: (bloc) => bloc.add(
      SendMessageRequested(
        message: 'How am I doing?',
        confirmAction: (_) async {
          fail('a reply with no proposal must not ask for confirmation');
        },
      ),
    ),
    verify: (bloc) {
      expect(bloc.state.messages.last.text, 'You spent less this week.');
      expect(transactions.stored, isEmpty);
    },
  );

  blocTest<ChatBloc, ChatState>(
    'an approved change that fails says so rather than looking done',
    // The user has every reason to think it went through.
    build: () {
      chat.turn = AiChatTurn(
        message: _model(proposal.title),
        proposal: proposal,
      );
      return ChatBloc(
        chatRepository: chat,
        applyAiAction: ApplyAiAction(
          transactions: _RefusingTransactionRepository(),
          budgets: budgets,
          auth: auth,
        ),
      );
    },
    seed: seeded,
    act: (bloc) => bloc.add(
      SendMessageRequested(
        message: 'Log 500 on dinner',
        confirmAction: (_) async => true,
      ),
    ),
    verify: (bloc) {
      expect(transactions.stored, isEmpty);
      expect(bloc.state.messages.last.text, contains("couldn't make that"));
      // The failure is reported in the transcript, not as an error state that
      // would hide the conversation behind a retry screen.
      expect(bloc.state.failure, isNull);
    },
  );

  blocTest<ChatBloc, ChatState>(
    'an approved budget is written with no spend figure of its own',
    // What has been spent is the server's to compute from the ledger; a
    // figure sent from here would be a guess at it (audit C5).
    build: () {
      chat.turn = AiChatTurn(
        message: _model('Set this budget?'),
        proposal: const AddBudgetAction(category: 'Dining', limitMinor: 500000),
      );
      return buildBloc();
    },
    seed: seeded,
    act: (bloc) => bloc.add(
      SendMessageRequested(
        message: 'Budget 5000 for dining',
        confirmAction: (_) async => true,
      ),
    ),
    verify: (_) {
      expect(budgets.saved.single.limitMinor, 500000);
      expect(budgets.saved.single.spentMinor, 0);
    },
  );

  blocTest<ChatBloc, ChatState>(
    'an approved income change goes through the profile endpoint',
    build: () {
      chat.turn = AiChatTurn(
        message: _model('Update your monthly income?'),
        proposal: const UpdateIncomeAction(monthlyIncomeMinor: 15000000),
      );
      return buildBloc();
    },
    seed: seeded,
    act: (bloc) => bloc.add(
      SendMessageRequested(
        message: 'My income is 150000',
        confirmAction: (_) async => true,
      ),
    ),
    verify: (_) => expect(auth.incomeMinor, 15000000),
  );
}

ChatMessage _model(String text) => ChatMessage(
  text: text,
  role: MessageRole.model,
  timestamp: DateTime.utc(2026, 12, 25),
);

class _FakeChatRepository implements ChatRepository {
  AiChatTurn turn = AiChatTurn(
    message: ChatMessage(
      text: 'ok',
      role: MessageRole.model,
      timestamp: DateTime.utc(2026, 12, 25),
    ),
  );

  @override
  Future<Result<AiChatTurn>> getChatResponse({
    required List<ChatMessage> history,
    required String message,
  }) async => Ok(turn);

  @override
  Future<Result<void>> saveMessage(
    String sessionId,
    ChatMessage message,
  ) async => const Ok(null);

  @override
  Future<Result<PageResult<ChatMessage>>> getMessagePage(
    String sessionId,
    PageRequest request,
  ) async => Ok(PageResult.last(const []));

  @override
  Future<Result<PageResult<ChatSession>>> getSessionPage(
    PageRequest request,
  ) async => Ok(PageResult.last(const []));

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBudgetRepository implements BudgetRepository {
  final List<BudgetEntity> saved = [];

  @override
  Future<Result<void>> saveBudget(BudgetEntity budget) async {
    saved.add(budget);
    return const Ok(null);
  }

  @override
  Future<Result<List<BudgetEntity>>> getBudgets() async => const Ok([]);

  @override
  Future<Result<void>> updateSpentAmount(
    String category,
    int amountMinor,
  ) async => const Ok(null);

  @override
  Future<Result<void>> deleteBudget(String budgetId) async => const Ok(null);
}

/// Fails every write, for the "approved and then failed" case.
class _RefusingTransactionRepository extends InMemoryTransactionRepository
    implements TransactionRepository {
  @override
  Future<Result<void>> addTransaction(TransactionEntity tx) async =>
      const Err(NetworkFailure());
}

class _FakeAuthRepository extends FakeAuthRepositoryBase {
  int? incomeMinor;

  @override
  Future<Result<void>> updateFinancialProfile({
    int? monthlyIncomeMinor,
    String? currency,
  }) async {
    incomeMinor = monthlyIncomeMinor;
    return const Ok(null);
  }
}
