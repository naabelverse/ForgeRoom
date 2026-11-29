import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../utils/constants.dart';
import 'admin_api.dart';

/// The signed-in admin. Stored under its own keys so an admin session never
/// collides with the app's `forge_auth_*` session in the same browser.
class AdminSession extends ChangeNotifier {
  AdminSession({http.Client? client}) : _client = client ?? http.Client();

  static const tokenKey = 'forge_admin_token';
  static const userKey = 'forge_admin_user';

  final http.Client _client;
  AppUser? _user;
  String? _token;

  AppUser? get user => _user;
  String? get token => _token;
  bool get signedIn => _token != null && _user != null;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(tokenKey);
    final raw = prefs.getString(userKey);
    try {
      _user = raw == null ? null : AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      _user = null;
    }
    notifyListeners();
  }

  /// Email + password via the app's login. Throws [AdminApiException] and
  /// stores nothing unless the account is an admin. The server re-checks the
  /// role on every admin call; this only spares a non-admin an empty console.
  Future<void> signIn(String email, String password) async {
    final http.Response res;
    try {
      res = await _client.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email.trim(), 'password': password}),
      );
    } on http.ClientException {
      throw const AdminApiException(0, "Can't reach the server. Check your connection.");
    }
    if (res.statusCode != 200) {
      throw AdminApiException(res.statusCode, AdminApi.errorText(res.body, res.statusCode));
    }
    final body = jsonDecode(res.body);
    final userJson = body is Map ? body['user'] : null;
    final token = body is Map ? body['token'] : null;
    if (userJson is! Map<String, dynamic> || token is! String) {
      throw const AdminApiException(500, 'Unexpected server response.');
    }
    if (userJson['role'] != 'admin') {
      throw const AdminApiException(403, "This account isn't an admin.");
    }
    _token = token;
    _user = AppUser.fromJson(userJson);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(tokenKey, token);
    await prefs.setString(userKey, jsonEncode(userJson));
    notifyListeners();
  }

  Future<void> signOut() async {
    if (_token == null && _user == null) return;
    _token = null;
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(tokenKey);
    await prefs.remove(userKey);
    notifyListeners();
  }
}
