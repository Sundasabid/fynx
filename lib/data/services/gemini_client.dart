import 'supabase_functions_client.dart';

/// Thin client for the `generate-gemini-content` Supabase Edge Function
/// (`supabase/functions/generate-gemini-content`) — the Blaze-free
/// replacement for the Firebase Cloud Function of the same purpose
/// (`functions/index.js`). This exists so the Gemini API key never ships
/// inside the app bundle — every call is proxied through a function that
/// holds the key server-side and requires a signed-in (Firebase) user.
///
/// The request/response shape mirrors the Gemini REST `generateContent`
/// API directly (`contents`/`tools`/`systemInstruction`/`generationConfig`
/// in, the raw `candidates` response out) so callers that used to build
/// `Content`/`Tool` objects for the `google_generative_ai` SDK only need to
/// build the equivalent JSON maps instead — the actual prompts, model
/// fallback lists, and JSON-cleaning logic are unchanged.
class GeminiClient {
  GeminiClient._();

  static Future<Map<String, dynamic>> generateContent({
    required String model,
    required List<Map<String, dynamic>> contents,
    List<Map<String, dynamic>>? tools,
    Map<String, dynamic>? systemInstruction,
    Map<String, dynamic>? generationConfig,
  }) async {
    return SupabaseFunctionsClient.invoke(
      'generate-gemini-content',
      timeout: const Duration(seconds: 60),
      body: {
        'model': model,
        'contents': contents,
        if (tools != null) 'tools': tools,
        if (systemInstruction != null) 'systemInstruction': systemInstruction,
        if (generationConfig != null) 'generationConfig': generationConfig,
      },
    );
  }

  /// Extracts the first candidate's concatenated text parts, mirroring the
  /// `google_generative_ai` SDK's `GenerateContentResponse.text` getter.
  static String? extractText(Map<String, dynamic> response) {
    final candidates = response['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) return null;
    final parts = (candidates.first as Map)['content']?['parts'] as List?;
    if (parts == null) return null;

    final buffer = StringBuffer();
    for (final part in parts) {
      final text = (part as Map)['text'] as String?;
      if (text != null) buffer.write(text);
    }
    return buffer.isEmpty ? null : buffer.toString();
  }

  /// Extracts every `functionCall` part from the first candidate, mirroring
  /// the SDK's `GenerateContentResponse.functionCalls`. Each entry is the
  /// raw `{"name": ..., "args": {...}}` map from the Gemini response.
  static List<Map<String, dynamic>> extractFunctionCalls(
    Map<String, dynamic> response,
  ) {
    final candidates = response['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) return const [];
    final parts = (candidates.first as Map)['content']?['parts'] as List?;
    if (parts == null) return const [];

    return parts
        .whereType<Map>()
        .where((p) => p['functionCall'] != null)
        .map((p) => Map<String, dynamic>.from(p['functionCall'] as Map))
        .toList();
  }

  /// Builds a `{"role": ..., "parts": [{"text": ...}]}` content entry.
  static Map<String, dynamic> textContent(String role, String text) => {
    'role': role,
    'parts': [
      {'text': text},
    ],
  };

  /// Builds a content entry carrying both a text prompt and an inline image
  /// (base64), used for the receipt-scanning multimodal call.
  static Map<String, dynamic> imageContent({
    required String text,
    required String mimeType,
    required String base64Data,
  }) => {
    'role': 'user',
    'parts': [
      {'text': text},
      {
        'inlineData': {'mimeType': mimeType, 'data': base64Data},
      },
    ],
  };

  /// Builds the `{"role": "model", "parts": [{"functionCall": ...}]}` entry
  /// that must be appended to `contents` after the model requests a tool
  /// call, before appending the matching `functionResponseContent`.
  static Map<String, dynamic> functionCallContent(
    Map<String, dynamic> functionCall,
  ) => {
    'role': 'model',
    'parts': [
      {'functionCall': functionCall},
    ],
  };

  /// Builds the `{"role": "function", ...}` entry carrying the result of a
  /// tool call back to the model, mirroring `Content.functionResponse`.
  static Map<String, dynamic> functionResponseContent(
    String name,
    Map<String, dynamic> response,
  ) => {
    'role': 'function',
    'parts': [
      {
        'functionResponse': {'name': name, 'response': response},
      },
    ],
  };
}
