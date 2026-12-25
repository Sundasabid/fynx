import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/ai_action.dart';
import '../entities/chat_message.dart';
import '../entities/chat_session.dart';
import '../entities/transaction.dart';

abstract class ChatRepository {
  /// One page of chat sessions, pinned first then newest (audit C1).
  Future<Result<PageResult<ChatSession>>> getSessionPage(PageRequest request);

  /// One page of a session's messages, oldest first, so a long
  /// conversation is not pulled down whole (audit C1).
  Future<Result<PageResult<ChatMessage>>> getMessagePage(
    String sessionId,
    PageRequest request,
  );
  Future<Result<void>> saveMessage(String sessionId, ChatMessage message);
  Future<Result<ChatSession>> createSession(String title);
  Future<Result<void>> updateSessionTitle(String sessionId, String title);
  Future<Result<void>> updateSessionPinStatus(String sessionId, bool isPinned);
  Future<Result<void>> deleteSession(String sessionId);

  /// Sends [message] and returns the assistant's reply.
  ///
  /// If the model asks to change the user's data, the call is validated
  /// against [allowedCategories] and [transactions] and then put to
  /// [confirmAction]; it runs only on explicit approval (audit C2). With no
  /// [confirmAction] supplied, every such request is refused.
  Future<Result<ChatMessage>> getChatResponse({
    required List<ChatMessage> history,
    required String message,
    required List<TransactionEntity> transactions,
    required List<String> allowedCategories,
    AiActionConfirmer? confirmAction,
  });

  /// A short coaching note for the given rule-based insights. Falls back to
  /// a canned note rather than failing, so this is always an `Ok`.
  Future<Result<String>> getInsightCoachNote({required String insightSummary});

  /// The daily tip. Falls back to a canned tip, so this is always an `Ok`.
  Future<Result<String>> getDailyFinancialTip();

  /// An AI "path to purchase" plan with category-wise reductions.
  Future<Result<String>> getPurchasePlan({
    required String purchaseName,
    required int amountMinor,
    required DateTime targetDate,
    required String financialSummary,
  });

  /// A personalised weekly savings challenge, as "Title | Description".
  Future<Result<String>> generateWeeklyChallenge({
    required String spendingSummary,
  });
}
