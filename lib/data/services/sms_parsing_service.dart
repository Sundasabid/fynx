import 'dart:convert';
import 'gemini_client.dart';
import '../../core/utils/app_logger.dart';

class SmsParsingException implements Exception {
  final String message;
  final Object? cause;
  SmsParsingException(this.message, [this.cause]);
  @override
  String toString() => 'SmsParsingException: $message${cause != null ? ' ($cause)' : ''}';
}

class SmsParsingService {
  /// Extracts transaction data from a raw SMS string.
  /// Uses Gemini to handle diverse bank formats in Pakistan.
  ///
  /// Returns:
  ///   - `Map<String, dynamic>` with parsed transaction fields when the SMS is a transaction
  ///   - `null` when the AI determines this SMS is not a transaction (OTP, marketing, etc.)
  ///
  /// Throws [SmsParsingException] on transient or recoverable errors (network failure,
  /// empty AI response, malformed JSON). Callers should treat these as retryable.
  Future<Map<String, dynamic>?> parseFinancialSms(String smsBody, List<String> availableCategories) async {
    final categoriesString = availableCategories.join(', ');

    final prompt = '''
      Analyze this SMS for "Fynx", a personal finance app in Pakistan.
      This SMS is likely a transaction alert from a bank or mobile wallet.

      --- SMS BODY ---
      "$smsBody"
      ----------------

      --- INSTRUCTIONS ---
      1. Identify if this is a financial transaction (Debit, Credit, Purchase, Transfer).
      2. If it is NOT a transaction (e.g., OTP, marketing, login alert), return {"isTransaction": false}.
      3. If it IS a transaction:
         - "merchantName": The store, person, or bank involved.
         - "amount": The transaction amount (numeric).
         - "isIncome": true if money was received/credited, false if spent/debited.
         - "category": Select one from: [$categoriesString].
         - "date": The date of transaction (if mentioned, else use today's date in YYYY-MM-DD).

      Return ONLY a raw JSON object:
      {
        "isTransaction": true,
        "merchantName": "Name",
        "amount": 0.0,
        "isIncome": false,
        "category": "Selected Category",
        "date": "YYYY-MM-DD"
      }
    ''';

    // Resilient model strategy — same fallback chain used for chat/receipts,
    // so a single model being unavailable/retired doesn't hard-fail SMS parsing.
    final modelsToTry = [
      'gemini-flash-latest',
      'gemini-3.8-flash',
    ];

    final content = [GeminiClient.textContent('user', prompt)];

    Object? lastError;
    Map<String, dynamic>? data;

    for (final modelName in modelsToTry) {
      try {
        AppLogger.debug('sms', 'trying model $modelName');
        final response = await GeminiClient.generateContent(
          model: modelName,
          contents: content,
        );
        final text = GeminiClient.extractText(response);

        if (text == null || text.isEmpty) {
          lastError = 'Gemini returned an empty response';
          continue;
        }

        // The response restates the SMS, so only its size is logged.
        AppLogger.debug(
          'sms',
          '$modelName answered ${AppLogger.describe(text)}',
        );

        try {
          final cleanedResponse = _cleanJson(text);
          data = jsonDecode(cleanedResponse) as Map<String, dynamic>;
          break; // success — stop trying further models
        } catch (jsonErr) {
          AppLogger.error(
            'sms',
            '$modelName returned unparseable JSON, ${AppLogger.describe(text)}',
            jsonErr,
          );
          lastError = jsonErr;
          continue;
        }
      } catch (e) {
        lastError = e;
        AppLogger.error('sms', 'model $modelName failed', e);
        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains("429") || errorStr.contains("503") || errorStr.contains("quota") || errorStr.contains("overloaded")) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
        continue;
      }
    }

    if (data == null) {
      throw SmsParsingException('Gemini call failed for all models', lastError);
    }

    if (data['isTransaction'] == true) {
      return data;
    }
    AppLogger.debug('sms', 'message is not a transaction');
    return null;
  }

  String _cleanJson(String text) {
    var cleaned = text.replaceAll('```json', '').replaceAll('```', '').trim();
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start != -1 && end != -1 && end > start) {
      return cleaned.substring(start, end + 1);
    }
    return cleaned;
  }
}
