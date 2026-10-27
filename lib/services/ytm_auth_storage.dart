import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/stream_server_config.dart';
import 'ytm_http_client.dart'
    if (dart.library.html) 'ytm_http_client_web.dart';

/// Stores YouTube Music browser auth headers (from ytmusicapi browser setup).
/// Sent to the server as [authHeaderName]; no OAuth client id is used.
class YtmAuthStorage {
  static const authHeaderName = 'X-YTMusic-Auth';
  static const _prefsKey = 'ytmusic_browser_auth_json';

  static Future<Map<String, String>?> loadHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveHeadersJson(String jsonText) async {
    final trimmed = jsonText.trim();
    if (trimmed.isEmpty) {
      throw const FormatException(
        'Paste the full headers JSON from ytmusicapi browser setup.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const FormatException(
        'Invalid JSON — copy the entire object (must start with { and end with }).',
      );
    }
    if (decoded is! Map || decoded.isEmpty) {
      throw const FormatException(
        'Expected a non-empty JSON object of HTTP headers.',
      );
    }
    final normalized = decoded.map(
      (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
    );

    await _pushToServer(normalized);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(normalized));
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    if (kIsWeb) {
      await _deleteServerSession();
    }
  }

  static Future<bool> get hasAuth async {
    final headers = await loadHeaders();
    return headers != null && headers.isNotEmpty;
  }

  /// Re-send stored headers so the Flask session cookie matches (web playback).
  static Future<void> syncSessionFromStorage() async {
    if (!kIsWeb) return;
    final headers = await loadHeaders();
    if (headers == null || headers.isEmpty) return;
    await _pushToServer(headers);
  }

  /// Base64-encoded JSON for [authHeaderName] (native / cross-origin API calls).
  static Future<Map<String, String>> requestAuthHeaders() async {
    final headers = await loadHeaders();
    if (headers == null || headers.isEmpty) return const {};
    final encoded = base64Encode(utf8.encode(jsonEncode(headers)));
    return {authHeaderName: encoded};
  }

  static http.Client _client() => createYtmHttpClient();

  static String _messageFromAuthResponse(http.Response response) {
    final raw = response.body.trim();
    if (raw.isNotEmpty) {
      try {
        final body = jsonDecode(raw);
        if (body is Map && body['message'] != null) {
          return body['message'].toString();
        }
      } catch (_) {}
    }
    final base = StreamServerConfig.baseUrl;
    if (raw.isEmpty) {
      return 'Auth sync failed: HTTP ${response.statusCode} (empty response). '
          'Is the API reachable at $base?';
    }
    return 'Auth sync failed: HTTP ${response.statusCode}';
  }

  static Future<void> _pushToServer(Map<String, String> headers) async {
    final uri = Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/auth');
    final client = _client();
    try {
      final response = await client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              ...StreamServerConfig.extraRequestHeaders,
            },
            body: jsonEncode(headers),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw Exception(_messageFromAuthResponse(response));
      }
    } finally {
      client.close();
    }
  }

  static Future<void> _deleteServerSession() async {
    final uri = Uri.parse('${StreamServerConfig.baseUrl}/ytmusic/auth');
    final client = _client();
    try {
      await client
          .delete(
            uri,
            headers: StreamServerConfig.extraRequestHeaders,
          )
          .timeout(const Duration(seconds: 15));
    } finally {
      client.close();
    }
  }
}
