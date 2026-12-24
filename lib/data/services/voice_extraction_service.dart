import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../models/voice/extracted_transaction.dart';
import '../../core/utils/app_logger.dart';

class VoiceExtractionException implements Exception {
  final String message;
  VoiceExtractionException(this.message);
  @override
  String toString() => message;
}

class VoiceExtractionService {
  /// Set by main.dart once Supabase.initialize() has actually succeeded.
  /// Lets the UI show a clear "not set up yet" message instead of a crash
  /// when SUPABASE_URL/SUPABASE_ANON_KEY haven't been configured.
  static bool isConfigured = false;

  Future<ExtractedTransaction> extractFromAudio({
    required List<int> audioBytes,
    required String mimeType,
  }) async {
    if (!isConfigured) {
      throw VoiceExtractionException(
        "Voice entry isn't set up yet. Add SUPABASE_URL/SUPABASE_ANON_KEY to "
        ".env and deploy the extract-transaction Edge Function.",
      );
    }

    try {
      // extract-transaction verifies a Firebase ID token itself (the public
      // anon key alone is rejected), same as the other Edge Functions.
      final idToken =
          await firebase_auth.FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null) {
        throw VoiceExtractionException(
          'Please sign in again to use voice entry.',
        );
      }

      final base64Audio = base64Encode(audioBytes);
      final response = await Supabase.instance.client.functions.invoke(
        'extract-transaction',
        headers: {'Authorization': 'Bearer $idToken'},
        body: {'audio': base64Audio, 'mimeType': mimeType},
      );

      if (response.status != 200) {
        throw VoiceExtractionException(
          'Extraction failed (status ${response.status}). Please try again or add the transaction manually.',
        );
      }

      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw VoiceExtractionException('Unexpected response from the server.');
      }
      if (data['error'] != null) {
        throw VoiceExtractionException(data['error'].toString());
      }

      return ExtractedTransaction.fromJson(data);
    } on VoiceExtractionException {
      rethrow;
    } on FunctionException catch (e) {
      // The supabase_flutter functions client throws this directly for any
      // non-2xx response instead of returning it — a 404 here almost always
      // means the Edge Function itself was never successfully deployed
      // under this exact name; a 500/502 usually means it deployed but
      // errored (e.g. GEMINI_API_KEY secret not set, or every model in the
      // fallback chain failed). Surface e.details directly in the message
      // (not just debugPrint) since a release APK has no attached console
      // to read debug logs from — this is the only way to see the real
      // cause without a USB-debug session.
      AppLogger.error(
        'voice',
        'extraction server returned HTTP ${e.status} (${e.reasonPhrase})',
        e.details,
      );
      final details = e.details;
      final detailText = details is Map ? (details['error']?.toString() ?? details.toString()) : details.toString();
      throw VoiceExtractionException(
        'Extraction server error (HTTP ${e.status}): $detailText',
      );
    } catch (e) {
      AppLogger.error('voice', 'extraction call failed', e);
      throw VoiceExtractionException(
        "Couldn't reach the extraction server. Please try again or add the transaction manually.",
      );
    }
  }
}
