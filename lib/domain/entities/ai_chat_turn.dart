import 'ai_action.dart';
import 'chat_message.dart';

/// One answer from the assistant.
///
/// Either it had something to say, or it is asking to change something — the
/// two never arrive together. A proposal is described by the confirmation
/// sheet, and a line of model prose beside it would be a second, unchecked
/// description of the same change.
///
/// A proposal is a *request*, not a result. Nothing has happened when one
/// arrives: the screen puts it to the person, and only an explicit approval
/// leads to a write (audit C2).
class AiChatTurn {
  const AiChatTurn({required this.message, this.proposal});

  /// What to show in the transcript. For a proposal this is the headline the
  /// action describes itself with, so the conversation reads sensibly after
  /// the sheet is gone either way.
  final ChatMessage message;

  /// The change the assistant is asking to make, if it asked for one.
  final AiAction? proposal;
}
