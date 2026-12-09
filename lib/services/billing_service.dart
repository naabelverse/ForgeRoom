import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/billing.dart';
import '../utils/constants.dart';
import 'auth_service.dart';

class BillingService {
  BillingService(this._auth);
  final AuthService _auth;

  Map<String, dynamic> _body(http.Response res) {
    try {
      final d = jsonDecode(res.body);
      return d is Map<String, dynamic> ? d : {};
    } catch (_) {
      return {};
    }
  }

  Future<Billing> me() async {
    final res = await http.get(
      Uri.parse('${AppConstants.apiBaseUrl}/api/billing/me'),
      headers: _auth.authHeaders(json: false),
    );
    if (res.statusCode != 200) {
      throw Exception(_body(res)['error'] ?? 'Could not load billing.');
    }
    return Billing.fromJson(_body(res));
  }

  /// Opens a generation ticket. Throws [QuotaExceeded] when the plan is used up.
  Future<String> startGeneration({bool rerender = false}) async {
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/ai/generations'),
      headers: _auth.authHeaders(),
      body: rerender ? jsonEncode({'rerender': true}) : null,
    );
    final body = _body(res);
    if (res.statusCode == 201) return body['generationId'] as String;
    if (res.statusCode == 402) {
      throw QuotaExceeded(
          Billing.fromJson(body['billing'] as Map<String, dynamic>));
    }
    throw Exception(body['error'] ?? 'Could not start the design.');
  }

  /// Starts an FPX payment for a Pro pass; returns Bayarcash's page and the order.
  Future<({String url, String orderNumber})> checkout() async {
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/billing/checkout'),
      headers: _auth.authHeaders(),
    );
    final body = _body(res);
    if (res.statusCode != 200 || body['url'] is! String) {
      throw Exception(body['error'] ?? 'Could not start the payment. Please try again.');
    }
    return (url: body['url'] as String, orderNumber: body['orderNumber'] as String);
  }
}
