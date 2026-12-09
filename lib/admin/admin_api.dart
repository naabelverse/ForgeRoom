import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/constants.dart';
import 'admin_session.dart';

/// A failed admin API call: HTTP status (0 when the server can't be reached)
/// and the server's error text.
class AdminApiException implements Exception {
  const AdminApiException(this.status, this.message);
  final int status;
  final String message;

  @override
  String toString() => message;
}

/// The admin console's client for /api/admin/*. Sends the admin's bearer
/// token; a 401/403 means the session is no longer an active admin, so it
/// signs out (the app falls back to the sign-in screen).
class AdminApi {
  AdminApi(this.session, {http.Client? client}) : _client = client ?? http.Client();

  final AdminSession session;
  final http.Client _client;

  Future<Map<String, dynamic>> get(String path, [Map<String, String>? query]) async =>
      _json(await _send('GET', path, query: query));

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async =>
      _json(await _send('POST', path, body: body));

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async =>
      _json(await _send('PATCH', path, body: body));

  Future<void> delete(String path) async => _send('DELETE', path);

  /// DELETE when the server replies with a body to show.
  Future<Map<String, dynamic>> deleteJson(String path) async => _json(await _send('DELETE', path));

  /// The raw body, for CSV exports.
  Future<String> getText(String path, [Map<String, String>? query]) async =>
      (await _send('GET', path, query: query)).body;

  Future<http.Response> _send(String method, String path,
      {Map<String, String>? query, Map<String, dynamic>? body}) async {
    var uri = Uri.parse('${AppConstants.apiBaseUrl}$path');
    final params = {...?query}..removeWhere((_, v) => v.isEmpty);
    if (params.isNotEmpty) uri = uri.replace(queryParameters: params);
    final req = http.Request(method, uri)..headers['Authorization'] = 'Bearer ${session.token}';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(req));
    } on http.ClientException {
      throw const AdminApiException(0, "Can't reach the server. Check your connection.");
    }
    if (res.statusCode == 401 || res.statusCode == 403) await session.signOut();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AdminApiException(res.statusCode, errorText(res.body, res.statusCode));
    }
    return res;
  }

  static Map<String, dynamic> _json(http.Response res) {
    final decoded = res.body.isEmpty ? null : jsonDecode(res.body);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  /// The server's `{ error }` text, or a generic line for the status.
  static String errorText(String body, int status) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is String) return decoded['error'] as String;
    } catch (_) {}
    return 'Request failed ($status).';
  }
}
