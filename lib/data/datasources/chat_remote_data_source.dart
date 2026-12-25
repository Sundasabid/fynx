import '../../core/error/failures.dart';
import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../models/chat_dto.dart';
import '../models/page_envelope.dart';

/// HTTP calls for chat: the transcript, and the AI endpoints behind it.
class ChatRemoteDataSource {
  const ChatRemoteDataSource(this._client);

  final ApiClient _client;

  // ------------------------------------------------------ transcript ---

  /// Sessions, pinned first then newest.
  ///
  /// The order is the server's (`is_pinned DESC, updated_at DESC`). Firestore
  /// cannot order on two fields without a composite index, so the app sorts
  /// each page after fetching it — which is wrong across page boundaries: a
  /// pinned session on page three stays below an unpinned one on page one.
  /// SQL fixes it, and this data source does no sorting at all.
  Future<PageResult<ChatSessionDto>> sessions(PageRequest request) {
    return _client.get(
      '/chat/sessions',
      query: {'cursor': request.cursor, 'limit': request.limit},
      fromData: (data) => PageEnvelope.read(data, ChatSessionDto.fromJson),
    );
  }

  /// One page of a session's messages, oldest first within the page.
  ///
  /// The cursor walks backwards — newest page first — because the screen
  /// opens at the bottom of a conversation and loads older turns upwards.
  Future<PageResult<ChatMessageDto>> messages(
    String sessionId,
    PageRequest request,
  ) {
    return _client.get(
      '/chat/sessions/$sessionId/messages',
      query: {'cursor': request.cursor, 'limit': request.limit},
      fromData: (data) => PageEnvelope.read(data, ChatMessageDto.fromJson),
    );
  }

  Future<ChatSessionDto> createSession(String title) {
    return _client.post<ChatSessionDto>(
      '/chat/sessions',
      body: {'title': title},
      fromData: (data) => ChatSessionDto.fromJson(data! as Map<String, dynamic>),
    );
  }

  /// Applies only what changed, so renaming a session cannot unpin it.
  Future<void> updateSession(
    String sessionId, {
    String? title,
    bool? isPinned,
  }) {
    return _client.send(
      '/chat/sessions/$sessionId',
      method: 'PATCH',
      body: {
        if (title != null) 'title': title,
        if (isPinned != null) 'isPinned': isPinned,
      },
    );
  }

  Future<void> deleteSession(String sessionId) =>
      _client.send('/chat/sessions/$sessionId', method: 'DELETE');

  Future<void> saveMessage(String sessionId, ChatMessageDto dto) {
    return _client.send(
      '/chat/sessions/$sessionId/messages',
      body: dto.toJson(),
    );
  }

  // --------------------------------------------------------- the AI ---

  /// One chat turn.
  ///
  /// The financial context is **not** sent. The server builds it from the
  /// database and caps it (audit H12) — the app used to serialise 30 days of
  /// merchants and amounts into every turn, re-sent once per model in the
  /// fallback chain, with no size limit. A client cannot inflate what it
  /// does not send.
  /// Answers with the reply text and, if the assistant asked to change
  /// something, the raw proposal — which the repository validates before
  /// anything is shown to the user.
  Future<ChatAnswerDto> chat({
    required String message,
    required List<ChatMessageDto> history,
  }) {
    return _client.post<ChatAnswerDto>(
      '/ai/chat',
      body: {
        'message': message,
        'history': [
          for (final turn in history)
            {'role': turn.role.name, 'text': turn.text},
        ],
      },
      fromData: ChatAnswerDto.read,
    );
  }

  /// The endpoints that answer with one piece of text.
  ///
  /// All four fall back to canned copy server-side rather than failing, so
  /// they answer 200 even when the model is unavailable — a dashboard should
  /// not show an error because a tip could not be generated.
  Future<String> dailyTip() => _plainText('/ai/tips/daily', const {});

  Future<String> coachNote({required String insightSummary}) =>
      _plainText('/ai/insights/coach-note', {
        'insightSummary': insightSummary,
      });

  Future<String> purchasePlan({
    required String purchaseName,
    required int amountMinor,
    required DateTime targetDate,
    required String financialSummary,
  }) => _plainText('/ai/purchase-plan', {
    'purchaseName': purchaseName,
    // Paise, like every other money field on the wire.
    'amountMinor': amountMinor,
    'targetDate': targetDate.toUtc().toIso8601String(),
    'financialSummary': financialSummary,
  });

  Future<String> weeklyChallenge({required String spendingSummary}) =>
      _plainText('/ai/challenges/weekly', {
        'spendingSummary': spendingSummary,
      });

  Future<String> _plainText(String path, Map<String, Object?> body) {
    return _client.post<String>(
      path,
      body: body,
      fromData: (data) => _text(data, 'text'),
    );
  }

  static String _text(Object? data, String key) {
    final value = data is Map ? data[key] : null;
    if (value is! String || value.isEmpty) {
      throw ServerFailure(debugDetail: 'response had no "$key" text');
    }
    return value;
  }
}
