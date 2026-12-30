import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/forwarded_sms.dart';
import '../entities/parsed_sms.dart';

abstract class ForwardedSmsRepository {
  Future<Result<void>> saveForwardedSms(ForwardedSmsEntity record);

  /// One page of forwarded messages, newest first (audit C1).
  Future<Result<PageResult<ForwardedSmsEntity>>> getForwardedSmsPage(
    PageRequest request,
  );
  Future<Result<void>> deleteForwardedSms(String id);

  /// Runs the shared SMS text through the AI parser.
  ///
  /// An [Ok] holding null means the text is not a transaction, which is a
  /// normal outcome rather than a failure.
  ///
  /// The caller does not pass the allowed categories. The server reads this
  /// user's own and clamps the model's answer to them, which is both more
  /// correct and not something a client can widen (audit H4).
  Future<Result<ParsedSms?>> parseWithAI(String rawText);
}
