import 'dart:convert';
import 'package:http/http.dart' as http;

/// The server's `error` message when the body is JSON with one, else [fallback].
String apiErrorMessage(http.Response res, String fallback) {
  try {
    final e = (jsonDecode(res.body) as Map)['error'];
    if (e is String && e.isNotEmpty) return e;
  } catch (_) {}
  return fallback;
}
