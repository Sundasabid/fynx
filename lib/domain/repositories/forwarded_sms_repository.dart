import '../entities/forwarded_sms.dart';

abstract class ForwardedSmsRepository {
  Future<void> saveForwardedSms(ForwardedSmsEntity record);
  Future<List<ForwardedSmsEntity>> getForwardedSms();
  Future<void> deleteForwardedSms(String id);

  /// Runs the shared SMS text through the AI parser.
  /// Returns null when the AI determines it isn't a transaction.
  Future<Map<String, dynamic>?> parseWithAI(
    String rawText,
    List<String> availableCategories,
  );
}
