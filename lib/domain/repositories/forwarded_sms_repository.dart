import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/forwarded_sms.dart';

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
  Future<Result<Map<String, dynamic>?>> parseWithAI(
    String rawText,
    List<String> availableCategories,
  );
}
