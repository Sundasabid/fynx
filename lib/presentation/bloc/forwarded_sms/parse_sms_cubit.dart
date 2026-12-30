import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/repositories/forwarded_sms_repository.dart';
import 'parse_sms_state.dart';

/// Reads one forwarded bank SMS through the server's parser.
///
/// The screen used to do this itself, with
/// `context.read<ForwardedSmsRepository>()` inside the widget and four
/// `setState` fields for the stage (CLAUDE.md never-ignore rules 3 and 4).
/// Nothing stopped a second tap on Parse starting a second read of the same
/// text, which costs a model call.
class ParseSmsCubit extends Cubit<ParseSmsState> {
  ParseSmsCubit({required this._smsRepository}) : super(const ParseSmsState());

  final ForwardedSmsRepository _smsRepository;

  /// Asks the server to read [rawText].
  ///
  /// Blank text is not sent, and a read already in flight is not started
  /// again.
  Future<void> parse(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isWorking) return;

    emit(const ParseSmsState(stage: ParseSmsStage.working));

    final result = await _smsRepository.parseWithAI(text);
    if (isClosed) return;

    switch (result) {
      case Ok(:final value) when value != null:
        emit(ParseSmsState(stage: ParseSmsStage.review, parsed: value));
      case Ok():
        // The parser read it and decided it is not a transaction. A real
        // answer, not a failure.
        emit(
          const ParseSmsState(
            stage: ParseSmsStage.failed,
            notATransaction: true,
          ),
        );
      case Err(:final failure):
        emit(ParseSmsState(stage: ParseSmsStage.failed, failure: failure));
    }
  }

  /// Back to the text box, keeping nothing from the last attempt.
  void reset() => emit(const ParseSmsState());
}
