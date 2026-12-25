import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../core/utils/app_logger.dart';
import '../../domain/entities/ai_chat_turn.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_session.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/usecases/chat/validate_ai_action.dart';
import '../datasources/chat_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/chat_dto.dart';

/// [ChatRepository] over the REST API.
class ApiChatRepository implements ChatRepository {
  const ApiChatRepository(this._remote);

  final ChatRemoteDataSource _remote;

  /// How much of the conversation is sent back as context.
  ///
  /// The server caps what it accepts too; this keeps the request small on
  /// someone's mobile data rather than relying on the far end to trim it.
  static const _historyTurns = 20;

  // ------------------------------------------------------ transcript ---

  @override
  Future<Result<PageResult<ChatSession>>> getSessionPage(PageRequest request) {
    return DioErrorMapper.guard(() async {
      final page = await _remote.sessions(request);
      return PageResult<ChatSession>(
        // No sorting here. The server orders pinned-then-newest, and sorting
        // a page after fetching it is wrong across page boundaries: a pinned
        // session on page three would stay below an unpinned one on page one.
        items: [for (final dto in page.items) dto.toEntity()],
        nextCursor: page.nextCursor,
      );
    });
  }

  @override
  Future<Result<PageResult<ChatMessage>>> getMessagePage(
    String sessionId,
    PageRequest request,
  ) {
    return DioErrorMapper.guard(() async {
      final page = await _remote.messages(sessionId, request);
      return PageResult<ChatMessage>(
        items: [for (final dto in page.items) dto.toEntity()],
        nextCursor: page.nextCursor,
      );
    });
  }

  @override
  Future<Result<void>> saveMessage(String sessionId, ChatMessage message) {
    return DioErrorMapper.guard(
      () => _remote.saveMessage(sessionId, ChatMessageDto.fromEntity(message)),
    );
  }

  @override
  Future<Result<ChatSession>> createSession(String title) {
    return DioErrorMapper.guard(() async {
      final dto = await _remote.createSession(title);
      return dto.toEntity();
    });
  }

  @override
  Future<Result<void>> updateSessionTitle(String sessionId, String title) {
    return DioErrorMapper.guard(
      () => _remote.updateSession(sessionId, title: title),
    );
  }

  @override
  Future<Result<void>> updateSessionPinStatus(String sessionId, bool isPinned) {
    return DioErrorMapper.guard(
      () => _remote.updateSession(sessionId, isPinned: isPinned),
    );
  }

  @override
  Future<Result<void>> deleteSession(String sessionId) =>
      DioErrorMapper.guard(() => _remote.deleteSession(sessionId));

  // --------------------------------------------------------- the AI ---

  @override
  Future<Result<AiChatTurn>> getChatResponse({
    required List<ChatMessage> history,
    required String message,
  }) {
    // The user's transactions and categories are not sent. The server builds
    // the financial context from the database and caps it (audit H12): the
    // app used to serialise 30 days of merchants and amounts into every turn,
    // re-sent once per model in the fallback chain, with no size limit. A
    // client cannot inflate what it does not send.
    return DioErrorMapper.guard(() async {
      final answer = await _remote.chat(
        message: message,
        history: [
          for (final turn in _recent(history)) ChatMessageDto.fromEntity(turn),
        ],
      );

      if (!answer.hasProposal) return AiChatTurn(message: _reply(answer.text));

      // A proposal is read strictly before it can reach a confirmation sheet.
      // The server validated it against the user's real categories and rows;
      // this checks the app is being handed the types and the units it is
      // about to display (audit C2).
      final read = AiActionValidator.readProposal(
        toolName: answer.toolName!,
        args: answer.args ?? const {},
      );

      return switch (read) {
        // The headline the action describes itself with, so the transcript
        // reads sensibly whether the person confirms or cancels.
        AiActionAccepted(:final action) => AiChatTurn(
          message: _reply(action.title),
          proposal: action,
        ),
        // A refused proposal becomes ordinary assistant text: something the
        // person can read is more use than a silent nothing.
        AiActionRejected(:final reason) => () {
          AppLogger.error(
            'chat',
            'a proposal was refused before it was shown: $reason',
          );
          return AiChatTurn(message: _reply(reason));
        }(),
      };
    });
  }

  ChatMessage _reply(String text) => ChatMessage(
    text: text,
    role: MessageRole.model,
    timestamp: DateTime.now().toUtc(),
  );

  /// The last [_historyTurns] turns, oldest first.
  Iterable<ChatMessage> _recent(List<ChatMessage> history) =>
      history.length <= _historyTurns
      ? history
      : history.skip(history.length - _historyTurns);

  @override
  Future<Result<String>> getDailyFinancialTip() => _withFallback(
    _remote.dailyTip,
    'Every small saving counts towards your big goals.',
    'daily tip',
  );

  @override
  Future<Result<String>> getInsightCoachNote({
    required String insightSummary,
  }) => _withFallback(
    () => _remote.coachNote(insightSummary: insightSummary),
    'Keep tracking your expenses to stay on top of your goals!',
    'coach note',
  );

  @override
  Future<Result<String>> getPurchasePlan({
    required String purchaseName,
    required int amountMinor,
    required DateTime targetDate,
    required String financialSummary,
  }) {
    // No fallback: an empty plan would look like advice. The screen shows a
    // retry instead.
    return DioErrorMapper.guard(
      () => _remote.purchasePlan(
        purchaseName: purchaseName,
        amountMinor: amountMinor,
        targetDate: targetDate,
        financialSummary: financialSummary,
      ),
    );
  }

  @override
  Future<Result<String>> generateWeeklyChallenge({
    required String spendingSummary,
  }) {
    return DioErrorMapper.guard(
      () => _remote.weeklyChallenge(spendingSummary: spendingSummary),
    );
  }

  /// Runs [body], falling back to [canned] if anything goes wrong.
  ///
  /// Always an `Ok`, as the interface promises. These two are decoration on
  /// a dashboard: a tip that could not be fetched should read as a slightly
  /// generic tip, not as an error banner over someone's spending. The real
  /// reason still reaches the log.
  Future<Result<String>> _withFallback(
    Future<String> Function() body,
    String canned,
    String what,
  ) async {
    final result = await DioErrorMapper.guard(body);
    return switch (result) {
      Ok(:final value) => Ok(value),
      Err(:final failure) => () {
        AppLogger.error('chat', '$what failed; using the canned one', failure);
        return Ok(canned);
      }(),
    };
  }
}
