import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';

class GarminService {
  static final _base = ApiConfig.baseUrl;

  static Future<String?> _token() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('auth_token');
  }

  static Map<String, String> _headers(String? token) => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  /// Returns {connected: bool, connectedAt: String?}
  static Future<Map<String, dynamic>> status() async {
    try {
      final token = await _token();
      final res = await http.get(
        Uri.parse('$_base/api/integrations/garmin/status'),
        headers: _headers(token),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'connected': false};
  }

  /// Opens Garmin Connect in the browser for the user to authorize.
  static Future<void> connect() async {
    final token = await _token();
    final res = await http.get(
      Uri.parse('$_base/api/integrations/garmin/auth-url'),
      headers: _headers(token),
    );
    if (res.statusCode != 200) {
      final body = jsonDecode(res.body);
      throw Exception(body['message'] ?? 'Could not get Garmin auth URL');
    }
    final url = (jsonDecode(res.body) as Map)['url'] as String;
    if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      throw Exception('Could not open browser');
    }
  }

  /// Push the next 2 weeks of training plan workouts to Garmin Connect.
  static Future<void> syncWorkouts() async {
    final token = await _token();
    final res = await http.post(
      Uri.parse('$_base/api/integrations/garmin/sync'),
      headers: _headers(token),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Sync failed (${res.statusCode}): ${res.body}');
    }
  }

  /// Remove Garmin connection for this account.
  static Future<void> disconnect() async {
    final token = await _token();
    await http.delete(
      Uri.parse('$_base/api/integrations/garmin'),
      headers: _headers(token),
    );
  }

  /// Handle the deep-link callback after Garmin authorization.
  /// Call this from your app's deep link handler with the full callback URI.
  static Future<void> handleCallback(Uri callbackUri) async {
    final oauthToken    = callbackUri.queryParameters['oauth_token'];
    final oauthVerifier = callbackUri.queryParameters['oauth_verifier'];
    if (oauthToken == null || oauthVerifier == null) return;

    final token = await _token();
    await http.post(
      Uri.parse('$_base/api/integrations/garmin/callback'),
      headers: _headers(token),
      body: jsonEncode({
        'oauthToken':    oauthToken,
        'oauthVerifier': oauthVerifier,
      }),
    );
  }
}
