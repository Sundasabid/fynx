import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Invokes this app's Supabase Edge Functions that stand in for Cloud
/// Functions the Firebase project's Spark (free) plan can't run — Cloud
/// Functions 2nd gen requires the Blaze billing plan even for free-tier
/// usage. Each target function verifies the caller's Firebase ID token
/// itself (see supabase/functions/_shared/google-auth.ts); Supabase's own
/// JWT check is disabled for them via `verify_jwt = false` in
/// supabase/config.toml, since there is no Supabase Auth session here.
class SupabaseFunctionsClient {
  SupabaseFunctionsClient._();

  static Future<Map<String, dynamic>> invoke(
    String functionName, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final baseUrl = dotenv.env['SUPABASE_URL'];
    final anonKey = dotenv.env['SUPABASE_ANON_KEY'];
    if (baseUrl == null || baseUrl.isEmpty || anonKey == null || anonKey.isEmpty) {
      throw Exception('Supabase is not configured.');
    }

    var authToken = anonKey;
    if (requireAuth) {
      final user = firebase_auth.FirebaseAuth.instance.currentUser;
      final idToken = await user?.getIdToken();
      if (idToken == null) throw Exception('Sign in required.');
      authToken = idToken;
    }

    final response = await http
        .post(
          Uri.parse('$baseUrl/functions/v1/$functionName'),
          headers: {
            'Content-Type': 'application/json',
            'apikey': anonKey,
            'Authorization': 'Bearer $authToken',
          },
          body: jsonEncode(body ?? <String, dynamic>{}),
        )
        .timeout(timeout);

    final decoded = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map && decoded['error'] != null
          ? decoded['error'].toString()
          : 'Request failed (${response.statusCode})';
      throw Exception(message);
    }

    return Map<String, dynamic>.from(decoded as Map);
  }
}
