import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../../core/error/failures.dart';
import '../error/http_error_mapper.dart';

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
      // A build configuration mistake, not something a user can fix, so the
      // detail goes to the log and the user gets the generic server message.
      throw const ServerFailure(debugDetail: 'Supabase is not configured.');
    }

    var authToken = anonKey;
    if (requireAuth) {
      final user = firebase_auth.FirebaseAuth.instance.currentUser;
      final idToken = await user?.getIdToken();
      if (idToken == null) {
        throw const UnauthorizedFailure(debugDetail: 'no Firebase ID token');
      }
      authToken = idToken;
    }

    final http.Response response;
    final Object? decoded;
    try {
      response = await http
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

      decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
    } catch (error) {
      // A dropped connection or a reply that is not JSON, mapped once here
      // rather than surfacing as a raw ClientException (audit H2).
      throw HttpErrorMapper.fromTransport(error);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      // The server's own `error` text names functions and tables, so it is
      // kept as debug detail and the status code decides what the user is
      // told (audit H2, CLAUDE.md §5).
      throw HttpErrorMapper.fromStatus(
        response.statusCode,
        debugDetail: decoded is Map && decoded['error'] != null
            ? decoded['error'].toString()
            : null,
      );
    }

    return Map<String, dynamic>.from(decoded as Map);
  }
}
