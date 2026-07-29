import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class SmsParsingException implements Exception {
  final String message;
  final Object? cause;
  SmsParsingException(this.message, [this.cause]);
  @override
  String toString() => 'SmsParsingException: $message${cause != null ? ' ($cause)' : ''}';
}

class SmsParsingService {
  final String apiKey;

  SmsParsingService({required this.apiKey});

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
      'gemini-1.5-flash',
      'gemini-2.0-flash',
      'gemini-flash-latest',
    ];

    Object? lastError;
    Map<String, dynamic>? data;

    for (final modelName in modelsToTry) {
      try {
        debugPrint("SmsParsingService: Trying model $modelName...");
        final model = GenerativeModel(model: modelName, apiKey: apiKey);
        final content = [Content.text(prompt)];
        final response = await model.generateContent(content);
        final text = response.text;

        if (text == null || text.isEmpty) {
          lastError = 'Gemini returned an empty response';
          continue;
        }

        debugPrint("SmsParsingService: Received response from $modelName: $text");

        try {
          final cleanedResponse = _cleanJson(text);
          data = jsonDecode(cleanedResponse) as Map<String, dynamic>;
          break; // success — stop trying further models
        } catch (jsonErr) {
          debugPrint("SmsParsingService: JSON parse failed for $modelName: $jsonErr. Raw: $text");
          lastError = jsonErr;
          continue;
        }
      } catch (e) {
        lastError = e;
        debugPrint("SmsParsingService: Model $modelName failed: $e");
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
    debugPrint("SmsParsingService: SMS was determined NOT to be a transaction.");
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
