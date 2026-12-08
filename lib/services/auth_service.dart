import 'dart:convert';
import 'dart:typed_data';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../utils/constants.dart';
import 'app_info.dart';

/// The one Google sign-in client, shared by login, register and [AuthService.logout].
final googleSignIn = GoogleSignIn(scopes: const ['email', 'profile', 'openid']);

class AuthService {
  static const _tokenKey = 'forge_auth_token';
  static const _userKey = 'forge_auth_user';

  String? _token;
  AppUser? _user;

  /// Ticket for the design run in progress; sent on every AI call.
  String? generationId;

  String? get token => _token;
  AppUser? get currentUser => _user;
  bool get isAuthenticated => _token != null && _user != null;

  Future<void> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
    final userJson = prefs.getString(_userKey);
    if (userJson != null) {
      try {
        _user = AppUser.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
      } catch (_) {
        _user = null;
        await prefs.remove(_userKey);
      }
    }
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/register'),
      headers: {'Content-Type': 'application/json', ...appHeaders},
      body: jsonEncode({'name': name, 'email': email, 'password': password}),
    );
    return _handleAuth(res);
  }

  Future<AppUser> login({required String email, required String password}) async {
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/login'),
      headers: {'Content-Type': 'application/json', ...appHeaders},
      body: jsonEncode({'email': email, 'password': password}),
    );
    return _handleAuth(res);
  }

  Future<AppUser> loginWithGoogle({String? idToken, String? accessToken}) async {
    final body = <String, String>{};
    if (idToken != null && idToken.isNotEmpty) body['idToken'] = idToken;
    if (accessToken != null && accessToken.isNotEmpty) {
      body['accessToken'] = accessToken;
    }
    if (body.isEmpty) {
      throw AuthException('Missing Google credentials.');
    }
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/google'),
      headers: {'Content-Type': 'application/json', ...appHeaders},
      body: jsonEncode(body),
    );
    return _handleAuth(res);
  }

  Future<AppUser> _handleAuth(http.Response res) async {
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final token = body['token'] as String?;
      final userMap = body['user'] as Map<String, dynamic>?;
      if (token == null || userMap == null) {
        throw AuthException('Malformed server response.');
      }
      _token = token;
      _user = AppUser.fromJson(userMap);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, jsonEncode(userMap));
      return _user!;
    }
    throw AuthException(body['error']?.toString() ?? 'Authentication failed.');
  }

  Future<void> requestPasswordOtp({required String email}) async {
    final res = await http.post(
      Uri.parse(
          '${AppConstants.apiBaseUrl}/api/auth/forgot-password/request-otp'),
      headers: {'Content-Type': 'application/json', ...appHeaders},
      body: jsonEncode({'email': email}),
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw AuthException(
        body['error']?.toString() ?? 'Could not send verification code.');
  }

  Future<void> verifyPasswordOtp({
    required String email,
    required String code,
  }) async {
    final res = await http.post(
      Uri.parse(
          '${AppConstants.apiBaseUrl}/api/auth/forgot-password/verify-otp'),
      headers: {'Content-Type': 'application/json', ...appHeaders},
      body: jsonEncode({'email': email, 'code': code}),
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw AuthException(
        body['error']?.toString() ?? 'Code verification failed.');
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/reset-password'),
      headers: {'Content-Type': 'application/json', ...appHeaders},
      body: jsonEncode({'email': email, 'code': code, 'password': password}),
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw AuthException(body['error']?.toString() ?? 'Password reset failed.');
  }

  /// Changes the signed-in user's password. Requires the current password for
  /// verification; the server rejects Google-only accounts and a wrong current
  /// password with a descriptive [AuthException].
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_token == null) {
      throw AuthException('You must be signed in to change your password.');
    }
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/change-password'),
      headers: authHeaders(),
      body: jsonEncode({
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      // The server signs out other devices and hands this one a fresh token.
      final token = body['token'];
      if (token is String && token.isNotEmpty) {
        _token = token;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_tokenKey, token);
      }
      return;
    }
    throw AuthException(
        body['error']?.toString() ?? 'Could not change password.');
  }

  /// Updates the signed-in user's profile (currently just the display name).
  /// On success the cached user + persisted session are refreshed so the rest
  /// of the app reflects the new name immediately.
  /// Uploads raw avatar bytes to the shared image store and returns the public
  /// URL the image is served from.
  Future<String> uploadAvatar(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
    if (_token == null) {
      throw AuthException('You must be signed in to upload an image.');
    }
    final headers = authHeaders(json: false);
    headers['Content-Type'] = contentType;
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/images'),
      headers: headers,
      body: bytes,
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final url = body['url']?.toString();
      if (url == null || url.isEmpty) {
        throw AuthException('Malformed server response.');
      }
      return url;
    }
    throw AuthException(body['error']?.toString() ?? 'Could not upload image.');
  }

  Future<AppUser> updateProfile({required String name, String? avatarUrl}) async {
    if (_token == null) {
      throw AuthException('You must be signed in to edit your profile.');
    }
    final res = await http.patch(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/me'),
      headers: authHeaders(),
      body: jsonEncode({
        'name': name,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      }),
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final userMap = body['user'] as Map<String, dynamic>?;
      if (userMap == null) {
        throw AuthException('Malformed server response.');
      }
      _user = AppUser.fromJson(userMap);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, jsonEncode(userMap));
      return _user!;
    }
    throw AuthException(body['error']?.toString() ?? 'Could not update profile.');
  }

  /// Permanently deletes the signed-in account and all its designs, then
  /// clears the local session. Password accounts must pass [password].
  Future<void> deleteAccount({String? password}) async {
    if (_token == null) {
      throw AuthException('You must be signed in to delete your account.');
    }
    final res = await http.delete(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/me'),
      headers: authHeaders(),
      body: jsonEncode({if (password != null) 'password': password}),
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) return logout();
    throw AuthException(body['error']?.toString() ?? 'Could not delete account.');
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    // Forget the Google account too, so the next "Continue with Google" asks
    // which account instead of silently signing the same one back in.
    try {
      await googleSignIn.signOut();
    } catch (_) {
      // No Google session or plugin (email accounts, tests): nothing to do.
    }
  }

  Map<String, String> authHeaders({bool json = true}) {
    return {
      if (json) 'Content-Type': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
      if (generationId != null) 'X-Generation-Id': generationId!,
      ...appHeaders,
    };
  }

  Map<String, dynamic> _decodeBody(http.Response res) {
    if (res.body.isEmpty) return {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {};
    } catch (_) {
      return {'error': 'Invalid server response (${res.statusCode}).'};
    }
  }
}

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}